package com.najmi.oreamnos;

import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.Log;

import androidx.annotation.NonNull;

import ai.onnxruntime.OnnxTensor;
import ai.onnxruntime.OnnxValue;
import ai.onnxruntime.OrtEnvironment;
import ai.onnxruntime.OrtSession;
import ai.onnxruntime.TensorInfo;

import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

import java.io.BufferedReader;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.nio.FloatBuffer;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * On-device PP-OCRv6 small text extraction, executed off the Flutter UI
 * thread. Only a file path crosses the channel — image bytes stay on device.
 *
 * Model paths are supplied by Dart after a checksum-verified first-use
 * download (Apache-2.0, PaddlePaddle PP-OCRv6_small_det / _small_rec ONNX
 * exports). Sessions are created once and reused; inference threads are
 * capped so repeated scans do not spike thermals.
 */
public final class LocalOcrRunner {
    private static final String TAG = "LocalOcr";

    private static final String ARG_PATH = "path";
    private static final String ARG_REQUEST_ID = "requestId";
    private static final String ARG_DET_PATH = "detPath";
    private static final String ARG_REC_PATH = "recPath";
    private static final String ARG_LABELS_PATH = "labelsPath";

    private static final int DET_LIMIT_SIDE = 960;
    private static final int DET_MIN_BOX_THRESHOLD = 20;
    private static final float DET_THRESH = 0.2f;
    private static final float DET_BOX_THRESH = 0.45f;
    private static final float DET_UNCLIP_RATIO = 1.4f;
    private static final int MAX_BOXES = 80;

    private static final int REC_HEIGHT = 48;
    private static final int REC_WIDTH = 320;
    private static final int MAX_IMAGE_DIM = 1600;

    private final ExecutorService executor;
    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private final Map<String, AtomicBoolean> cancellations = new ConcurrentHashMap<>();

    private OrtEnvironment environment;
    private OrtSession detSession;
    private OrtSession recSession;
    private List<String> labels;
    private boolean loggedVocab;

    public LocalOcrRunner() {
        this.executor = Executors.newSingleThreadExecutor(r -> {
            Thread thread = new Thread(r, "oreamnos-local-ocr");
            thread.setDaemon(true);
            return thread;
        });
    }

    public void attach(MethodChannel channel) {
        channel.setMethodCallHandler(this::onMethodCall);
    }

    /** Cancels every queued/in-flight job and releases native sessions. */
    public void shutdown() {
        for (AtomicBoolean flag : cancellations.values()) {
            flag.set(true);
        }
        cancellations.clear();
        executor.shutdownNow();
        synchronized (this) {
            closeQuietly(detSession);
            closeQuietly(recSession);
            detSession = null;
            recSession = null;
        }
    }

    private void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        switch (call.method) {
            case "extract": {
                final String path = call.argument(ARG_PATH);
                final String requestId = call.argument(ARG_REQUEST_ID);
                final String detPath = call.argument(ARG_DET_PATH);
                final String recPath = call.argument(ARG_REC_PATH);
                final String labelsPath = call.argument(ARG_LABELS_PATH);
                if (path == null || requestId == null
                        || detPath == null || recPath == null || labelsPath == null) {
                    result.error("BAD_ARGS", "Missing image, request id or model paths.", null);
                    return;
                }
                final AtomicBoolean cancelled = new AtomicBoolean(false);
                cancellations.put(requestId, cancelled);
                executor.execute(() -> {
                    try {
                        if (cancelled.get()) throw failure("CANCELLED", "Scan cancelled.");
                        Map<String, Object> reply = extract(
                                path, detPath, recPath, labelsPath, cancelled);
                        mainHandler.post(() -> result.success(reply));
                    } catch (OcrFailure e) {
                        final String code = e.code;
                        final String message = e.getMessage();
                        mainHandler.post(() -> result.error(code, message, null));
                    } catch (Throwable t) {
                        Log.e(TAG, "Local OCR failed", t);
                        mainHandler.post(() ->
                                result.error("UNKNOWN", "Local OCR failed unexpectedly.", null));
                    } finally {
                        cancellations.remove(requestId);
                    }
                });
                break;
            }
            case "cancel": {
                final String requestId = call.argument(ARG_REQUEST_ID);
                if (requestId != null) {
                    AtomicBoolean flag = cancellations.get(requestId);
                    if (flag != null) flag.set(true);
                }
                result.success(null);
                break;
            }
            default:
                result.notImplemented();
        }
    }

    private Map<String, Object> extract(String path, String detPath, String recPath,
                                        String labelsPath, AtomicBoolean cancelled)
            throws OcrFailure {
        long started = SystemClock.elapsedRealtime();
        ensureSessions(detPath, recPath, labelsPath);

        Bitmap bitmap = decodeImage(path);
        List<Box> boxes = detect(bitmap, cancelled);
        List<Map<String, Object>> lines = recognize(bitmap, boxes, cancelled);

        StringBuilder rawText = new StringBuilder();
        for (Map<String, Object> line : lines) {
            if (rawText.length() > 0) rawText.append('\n');
            rawText.append((String) line.get("text"));
        }

        Map<String, Object> reply = new HashMap<>();
        reply.put("lines", lines);
        reply.put("rawText", rawText.toString());
        reply.put("engine", "ppocrv6-small-onnx");
        reply.put("elapsedMs", SystemClock.elapsedRealtime() - started);
        Log.i(TAG, "Detected " + lines.size() + " lines in "
                + (SystemClock.elapsedRealtime() - started) + "ms");
        return reply;
    }

    // -----------------------------------------------------------------
    // Session setup
    // -----------------------------------------------------------------

    private synchronized void ensureSessions(String detPath, String recPath,
                                             String labelsPath) throws OcrFailure {
        if (detSession != null && recSession != null) return;

        byte[] detBytes = readFile(detPath);
        byte[] recBytes = readFile(recPath);
        if (detBytes == null || recBytes == null) {
            throw failure("MODEL_MISSING", "PP-OCRv6 model files are missing.");
        }

        try {
            environment = OrtEnvironment.getEnvironment();
            OrtSession.SessionOptions options = new OrtSession.SessionOptions();
            options.setIntraOpNumThreads(2);
            detSession = environment.createSession(detBytes, options);
            recSession = environment.createSession(recBytes, options);

            labels = readLabels(labelsPath);
        } catch (IOException e) {
            throw failure("MODEL_MISSING", "Could not read OCR labels.");
        } catch (Exception e) {
            Log.e(TAG, "Could not create ONNX sessions", e);
            throw failure("INFERENCE_FAILED", "Could not initialise local OCR.");
        }
    }

    private static byte[] readFile(String path) {
        File file = new File(path);
        if (!file.exists() || !file.isFile()) {
            Log.w(TAG, "Missing model file: " + path);
            return null;
        }
        try (InputStream in = new FileInputStream(file);
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            byte[] buffer = new byte[16 * 1024];
            int read;
            while ((read = in.read(buffer)) != -1) {
                out.write(buffer, 0, read);
            }
            return out.toByteArray();
        } catch (IOException e) {
            Log.w(TAG, "Could not read model file: " + path);
            return null;
        }
    }

    private static List<String> readLabels(String path) throws IOException {
        List<String> chars = new ArrayList<>();
        try (BufferedReader reader = new BufferedReader(
                new InputStreamReader(new FileInputStream(path), StandardCharsets.UTF_8))) {
            String line;
            while ((line = reader.readLine()) != null) {
                chars.add(line);
            }
        }
        return chars;
    }

    // -----------------------------------------------------------------
    // Detection (DBNet post-process)
    // -----------------------------------------------------------------

    private Bitmap decodeImage(String path) throws OcrFailure {
        BitmapFactory.Options bounds = new BitmapFactory.Options();
        bounds.inJustDecodeBounds = true;
        BitmapFactory.decodeFile(path, bounds);
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
            throw failure("DECODE_FAILED", "The image could not be decoded.");
        }

        int longest = Math.max(bounds.outWidth, bounds.outHeight);
        int sample = 1;
        while (longest / sample > MAX_IMAGE_DIM) sample *= 2;

        BitmapFactory.Options options = new BitmapFactory.Options();
        options.inSampleSize = sample;
        options.inPreferredConfig = Bitmap.Config.ARGB_8888;
        Bitmap bitmap = BitmapFactory.decodeFile(path, options);
        if (bitmap == null) {
            throw failure("DECODE_FAILED", "The image could not be decoded.");
        }
        return bitmap;
    }

    private List<Box> detect(Bitmap bitmap, AtomicBoolean cancelled) throws OcrFailure {
        int[] size = resizeForDetection(bitmap.getWidth(), bitmap.getHeight());
        int width = size[0];
        int height = size[1];
        Bitmap resized = Bitmap.createScaledBitmap(bitmap, width, height, true);

        float[] input = new float[3 * height * width];
        int plane = height * width;
        for (int y = 0; y < height; y++) {
            for (int x = 0; x < width; x++) {
                int pixel = resized.getPixel(x, y);
                int index = y * width + x;
                // DecodeImage uses BGR in the PaddleOCR export config.
                input[index] = (((pixel & 0xFF) / 255f) - 0.485f) / 0.229f;                 // B
                input[plane + index] = ((((pixel >> 8) & 0xFF) / 255f) - 0.456f) / 0.224f;    // G
                input[2 * plane + index] = ((((pixel >> 16) & 0xFF) / 255f) - 0.406f) / 0.225f; // R
            }
        }

        try (OnnxTensor tensor = OnnxTensor.createTensor(
                environment, FloatBuffer.wrap(input), new long[]{1, 3, height, width});
             OrtSession.Result result = detSession.run(Collections.singletonMap("x", tensor))) {

            OnnxValue value = result.get(0);
            FloatBuffer buffer = ((OnnxTensor) value).getFloatBuffer();
            float[] probability = new float[buffer.remaining()];
            buffer.get(probability);
            if (probability.length < width * height) {
                throw failure("INFERENCE_FAILED", "Detection output had an unexpected shape.");
            }
            return dbPostProcess(probability, width, height,
                    bitmap.getWidth(), bitmap.getHeight(), cancelled);
        } catch (OcrFailure e) {
            throw e;
        } catch (Exception e) {
            Log.e(TAG, "Detection failed", e);
            throw failure("INFERENCE_FAILED", "Text detection failed.");
        }
    }

    private static int[] resizeForDetection(int width, int height) {
        float ratio = Math.min(1f, (float) DET_LIMIT_SIDE / Math.max(width, height));
        int scaledW = Math.max(32, Math.round(width * ratio / 32f) * 32);
        int scaledH = Math.max(32, Math.round(height * ratio / 32f) * 32);
        return new int[]{scaledW, scaledH};
    }

    /**
     * Connected-component approximation of DBPostProcess: threshold the
     * probability map, flood-fill 4-connected regions and expand each box by
     * the configured unclip ratio. Sufficient for broadcast stat panels;
     * scores stay flagged as drafts in the Dart parser.
     */
    private List<Box> dbPostProcess(float[] probability, int width, int height,
                                    int originalWidth, int originalHeight,
                                    AtomicBoolean cancelled) throws OcrFailure {
        int count = width * height;
        boolean[] mask = new boolean[count];
        int[] visited = new int[count];
        java.util.Arrays.fill(visited, -1);
        for (int i = 0; i < count; i++) {
            mask[i] = probability[i] >= DET_THRESH;
        }

        List<Box> boxes = new ArrayList<>();
        int[] queue = new int[count];
        int component = 0;
        for (int seed = 0; seed < count; seed++) {
            if (!mask[seed] || visited[seed] != -1) continue;
            if ((seed & 0xFFF) == 0 && cancelled.get()) throw failure("CANCELLED", "Scan cancelled.");

            int head = 0;
            int tail = 0;
            queue[tail++] = seed;
            visited[seed] = component;
            int minX = width, maxX = 0, minY = height, maxY = 0;
            float maxScore = 0f;
            int area = 0;

            while (head < tail) {
                int index = queue[head++];
                int x = index % width;
                int y = index / width;
                if (x < minX) minX = x;
                if (x > maxX) maxX = x;
                if (y < minY) minY = y;
                if (y > maxY) maxY = y;
                if (probability[index] > maxScore) maxScore = probability[index];
                area++;

                if (x > 0 && visited[index - 1] == -1) {
                    visited[index - 1] = component;
                    queue[tail++] = index - 1;
                }
                if (x < width - 1 && visited[index + 1] == -1) {
                    visited[index + 1] = component;
                    queue[tail++] = index + 1;
                }
                if (y > 0 && visited[index - width] == -1) {
                    visited[index - width] = component;
                    queue[tail++] = index - width;
                }
                if (y < height - 1 && visited[index + width] == -1) {
                    visited[index + width] = component;
                    queue[tail++] = index + width;
                }
            }

            if (area >= DET_MIN_BOX_THRESHOLD && maxScore >= DET_BOX_THRESH) {
                float centerX = (minX + maxX + 1) / 2f;
                float centerY = (minY + maxY + 1) / 2f;
                float halfW = (maxX - minX + 1) / 2f * DET_UNCLIP_RATIO;
                float halfH = (maxY - minY + 1) / 2f * DET_UNCLIP_RATIO;
                float scaleX = (float) originalWidth / width;
                float scaleY = (float) originalHeight / height;
                float left = Math.max(0f, (centerX - halfW) * scaleX);
                float top = Math.max(0f, (centerY - halfH) * scaleY);
                float right = Math.min(originalWidth, (centerX + halfW) * scaleX);
                float bottom = Math.min(originalHeight, (centerY + halfH) * scaleY);
                if (right - left >= 12f && bottom - top >= 12f) {
                    boxes.add(new Box(left, top, right, bottom, maxScore));
                }
            }
            component++;
        }

        boxes.sort(Comparator.comparingDouble((Box b) -> b.top).thenComparingDouble(b -> b.left));
        return boxes.size() > MAX_BOXES ? new ArrayList<>(boxes.subList(0, MAX_BOXES)) : boxes;
    }

    // -----------------------------------------------------------------
    // Recognition (CTC greedy decode)
    // -----------------------------------------------------------------

    private List<Map<String, Object>> recognize(Bitmap bitmap, List<Box> boxes,
                                                AtomicBoolean cancelled) throws OcrFailure {
        List<Map<String, Object>> lines = new ArrayList<>();
        for (Box box : boxes) {
            if (cancelled.get()) throw failure("CANCELLED", "Scan cancelled.");

            int padding = 4;
            int left = Math.max(0, (int) box.left - padding);
            int top = Math.max(0, (int) box.top - padding);
            int right = Math.min(bitmap.getWidth(), (int) Math.ceil(box.right) + padding);
            int bottom = Math.min(bitmap.getHeight(), (int) Math.ceil(box.bottom) + padding);
            if (right <= left || bottom <= top) continue;

            Bitmap crop = Bitmap.createBitmap(bitmap, left, top, right - left, bottom - top);
            int targetWidth = Math.max(32, Math.min(REC_WIDTH,
                    Math.round((float) (right - left) * REC_HEIGHT / (bottom - top))));
            Bitmap scaled = Bitmap.createScaledBitmap(crop, targetWidth, REC_HEIGHT, true);

            float[] input = new float[3 * REC_HEIGHT * REC_WIDTH];
            int plane = REC_HEIGHT * REC_WIDTH;
            for (int y = 0; y < REC_HEIGHT; y++) {
                for (int x = 0; x < REC_WIDTH; x++) {
                    int pixel = x < targetWidth ? scaled.getPixel(x, y) : 0;
                    int index = y * REC_WIDTH + x;
                    input[index] = normalize((pixel & 0xFF) / 255f);                  // B
                    input[plane + index] = normalize(((pixel >> 8) & 0xFF) / 255f);    // G
                    input[2 * plane + index] = normalize(((pixel >> 16) & 0xFF) / 255f); // R
                }
            }

            try (OnnxTensor tensor = OnnxTensor.createTensor(
                    environment, FloatBuffer.wrap(input),
                    new long[]{1, 3, REC_HEIGHT, REC_WIDTH});
                 OrtSession.Result result = recSession.run(Collections.singletonMap("x", tensor))) {

                OnnxValue value = result.get(0);
                OnnxTensor tensorValue = (OnnxTensor) value;
                long[] shape = ((TensorInfo) tensorValue.getInfo()).getShape();
                int vocab = shape.length > 0 ? (int) shape[shape.length - 1] : 0;
                if (!loggedVocab) {
                    Log.i(TAG, "Recognition vocab=" + vocab + " labels=" + labels.size());
                    loggedVocab = true;
                }

                FloatBuffer buffer = tensorValue.getFloatBuffer();
                float[] logits = new float[buffer.remaining()];
                buffer.get(logits);
                Decoded decoded = decodeCtc(logits, vocab);
                if (decoded.text.isEmpty()) continue;

                Map<String, Object> line = new HashMap<>();
                line.put("text", decoded.text);
                line.put("box", new float[]{box.left, box.top, box.right, box.bottom});
                line.put("confidence", decoded.confidence);
                lines.add(line);
            } catch (Exception e) {
                Log.w(TAG, "Recognition failed for one box", e);
            }
        }
        return lines;
    }

    private static float normalize(float value) {
        return (value - 0.5f) / 0.5f;
    }

    /**
     * Greedy CTC decode. The vocabulary size comes from the ONNX output shape
     * (18,710 for PP-OCRv6 small): 18,708 dict chars + space + blank. Deriving
     * it from the label file used to slice logits at the wrong stride, which
     * drifted every timestep and produced random symbols.
     */
    private Decoded decodeCtc(float[] logits, int vocab) {
        if (vocab <= 1 || logits.length < vocab) return new Decoded("", 0f);
        if (logits.length % vocab != 0) {
            Log.w(TAG, "Unexpected logit length " + logits.length + " for vocab " + vocab);
            return new Decoded("", 0f);
        }
        int blank = vocab - 1;
        int steps = logits.length / vocab;
        StringBuilder text = new StringBuilder();
        int previous = -1;
        float minProbability = 1f;

        for (int step = 0; step < steps; step++) {
            int offset = step * vocab;
            float best = Float.NEGATIVE_INFINITY;
            for (int i = 0; i < vocab; i++) {
                if (logits[offset + i] > best) best = logits[offset + i];
            }
            double sum = 0.0;
            for (int i = 0; i < vocab; i++) {
                sum += Math.exp(logits[offset + i] - best);
            }
            int bestIndex = 0;
            for (int i = 0; i < vocab; i++) {
                if (logits[offset + i] == best) {
                    bestIndex = i;
                    break;
                }
            }
            float probability = (float) (1.0 / sum);
            if (bestIndex < blank && bestIndex < labels.size()) {
                minProbability = Math.min(minProbability, probability);
                if (bestIndex != previous) {
                    text.append(labels.get(bestIndex));
                }
            }
            previous = bestIndex;
        }
        return new Decoded(text.toString().trim(), minProbability);
    }

    // -----------------------------------------------------------------
    // Helpers
    // -----------------------------------------------------------------

    private static OcrFailure failure(String code, String message) {
        return new OcrFailure(code, message);
    }

    private static void closeQuietly(OrtSession session) {
        if (session == null) return;
        try {
            session.close();
        } catch (Exception ignored) {
        }
    }

    private static final class OcrFailure extends Exception {
        final String code;

        OcrFailure(String code, String message) {
            super(message);
            this.code = code;
        }
    }

    private static final class Box {
        final float left;
        final float top;
        final float right;
        final float bottom;
        final float score;

        Box(float left, float top, float right, float bottom, float score) {
            this.left = left;
            this.top = top;
            this.right = right;
            this.bottom = bottom;
            this.score = score;
        }
    }

    private static final class Decoded {
        final String text;
        final float confidence;

        Decoded(String text, float confidence) {
            this.text = text;
            this.confidence = confidence;
        }
    }
}
