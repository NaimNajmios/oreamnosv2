package com.najmi.oreamnos;

import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Matrix;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.Log;

import androidx.annotation.NonNull;
import androidx.exifinterface.media.ExifInterface;

import ai.onnxruntime.NodeInfo;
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
    private static final long IDLE_RELEASE_MS = 2 * 60 * 1000L;
    private final Runnable releaseIdleSessions = this::releaseIdleSessions;
    private final Map<String, AtomicBoolean> cancellations = new ConcurrentHashMap<>();

    private OrtEnvironment environment;
    private OrtSession detSession;
    private OrtSession recSession;
    private List<String> labels;
    private boolean loggedVocab;
    /** Fixed width of the recognition input, or -1 when the ONNX axis is dynamic. */
    private int recInputWidth = REC_WIDTH;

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

    /** Loads the ONNX graphs on the daemon thread before the first scan. */
    public void prewarm(String detPath, String recPath, String labelsPath) {
        executor.execute(() -> {
            synchronized (this) {
                if (detSession != null && recSession != null) return;
            }
            try {
                ensureSessions(detPath, recPath, labelsPath);
            } catch (OcrFailure e) {
                Log.w(TAG, "OCR prewarm skipped: " + e.getMessage());
            }
        });
    }

    private void scheduleIdleRelease() {
        mainHandler.removeCallbacks(releaseIdleSessions);
        mainHandler.postDelayed(releaseIdleSessions, IDLE_RELEASE_MS);
    }

    private void releaseIdleSessions() {
        synchronized (this) {
            if (detSession == null && recSession == null) return;
            closeQuietly(detSession);
            closeQuietly(recSession);
            detSession = null;
            recSession = null;
            labels = null;
            Log.i(TAG, "Released idle ONNX sessions");
        }
    }

    /** Cancels every queued/in-flight job and releases native sessions. */
    public void shutdown() {
        mainHandler.removeCallbacks(releaseIdleSessions);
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
            case "prewarm": {
                final String detPath = call.argument(ARG_DET_PATH);
                final String recPath = call.argument(ARG_REC_PATH);
                final String labelsPath = call.argument(ARG_LABELS_PATH);
                if (detPath == null || recPath == null || labelsPath == null) {
                    result.error("BAD_ARGS", "Missing model paths.", null);
                    return;
                }
                prewarm(detPath, recPath, labelsPath);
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
        mainHandler.removeCallbacks(releaseIdleSessions);

        Bitmap bitmap = null;
        try {
            bitmap = decodeImage(path);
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
        } finally {
            if (bitmap != null) bitmap.recycle();
            scheduleIdleRelease();
        }
    }

    // -----------------------------------------------------------------
    // Session setup
    // -----------------------------------------------------------------

    private synchronized void ensureSessions(String detPath, String recPath,
                                             String labelsPath) throws OcrFailure {
        if (detSession != null && recSession != null) return;

        File detFile = new File(detPath);
        File recFile = new File(recPath);
        if (!detFile.isFile() || !recFile.isFile()) {
            throw failure("MODEL_MISSING", "PP-OCRv6 model files are missing.");
        }

        try {
            environment = OrtEnvironment.getEnvironment();
            OrtSession.SessionOptions options = new OrtSession.SessionOptions();
            options.setIntraOpNumThreads(2);
            // Path-based sessions let ONNX map the graphs instead of copying
            // ~30 MB of model bytes into the Java heap first.
            detSession = environment.createSession(detPath, options);
            recSession = environment.createSession(recPath, options);

            labels = readLabels(labelsPath);

            try {
                NodeInfo input = recSession.getInputInfo().get("x");
                if (input != null && input.getInfo() instanceof TensorInfo) {
                    long[] shape = ((TensorInfo) input.getInfo()).getShape();
                    if (shape.length >= 4) {
                        recInputWidth = shape[3] > 0 ? (int) shape[3] : -1;
                    }
                }
            } catch (Exception ignored) {
                // Keep the PaddleOCR default width when metadata is unavailable.
            }
            scheduleIdleRelease();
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
        int rotation = exifRotation(path);
        if (rotation != 0) {
            Matrix matrix = new Matrix();
            matrix.postRotate(rotation);
            Bitmap rotated = Bitmap.createBitmap(
                    bitmap, 0, 0, bitmap.getWidth(), bitmap.getHeight(), matrix, true);
            if (rotated != bitmap) bitmap.recycle();
            bitmap = rotated;
        }
        return bitmap;
    }

    private static int exifRotation(String path) {
        try {
            ExifInterface exif = new ExifInterface(path);
            int orientation = exif.getAttributeInt(
                    ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL);
            switch (orientation) {
                case ExifInterface.ORIENTATION_ROTATE_90: return 90;
                case ExifInterface.ORIENTATION_ROTATE_180: return 180;
                case ExifInterface.ORIENTATION_ROTATE_270: return 270;
                default: return 0;
            }
        } catch (IOException | IllegalArgumentException e) {
            return 0;
        }
    }

    private List<Box> detect(Bitmap bitmap, AtomicBoolean cancelled) throws OcrFailure {
        int[] size = resizeForDetection(bitmap.getWidth(), bitmap.getHeight());
        int width = size[0];
        int height = size[1];
        Bitmap resized = Bitmap.createScaledBitmap(bitmap, width, height, true);

        float[] input = new float[3 * height * width];
        int plane = height * width;
        int[] pixels = new int[width * height];
        resized.getPixels(pixels, 0, width, 0, 0, width, height);
        for (int y = 0; y < height; y++) {
            for (int x = 0; x < width; x++) {
                int pixel = pixels[y * width + x];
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
     * probability map, flood-fill 4-connected regions, score by the mean
     * probability inside the box (PaddleOCR box_score_fast), then expand with
     * DB's area/perimeter unclip distance. Over-tall merged regions are split
     * by row gaps so tight stat rows do not become one giant crop.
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
            float sumScore = 0f;
            int area = 0;

            while (head < tail) {
                int index = queue[head++];
                int x = index % width;
                int y = index / width;
                if (x < minX) minX = x;
                if (x > maxX) maxX = x;
                if (y < minY) minY = y;
                if (y > maxY) maxY = y;
                sumScore += probability[index];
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

            float meanScore = area == 0 ? 0f : sumScore / area;
            if (area >= DET_MIN_BOX_THRESHOLD && meanScore >= DET_BOX_THRESH) {
                float w = maxX - minX + 1f;
                float h = maxY - minY + 1f;
                // DBPostProcess.unclip: distance = polygon area * ratio / perimeter.
                float distance = (w * h * DET_UNCLIP_RATIO) / (2f * (w + h));
                float scaleX = (float) originalWidth / width;
                float scaleY = (float) originalHeight / height;

                for (int[] row : splitRows(mask, width, minX, maxX, minY, maxY)) {
                    float left = Math.max(0f, (minX - distance) * scaleX);
                    float top = Math.max(0f, (row[0] - distance) * scaleY);
                    float right = Math.min(originalWidth, (maxX + 1 + distance) * scaleX);
                    float bottom = Math.min(originalHeight, (row[1] + 1 + distance) * scaleY);
                    if (right - left >= 12f && bottom - top >= 12f) {
                        boxes.add(new Box(left, top, right, bottom, meanScore));
                    }
                }
            }
            component++;
        }

        // Group nearly-equal y positions into the same visual row, then sort
        // left→right inside each row.
        boxes.sort((a, b) -> {
            float tolerance = Math.max(a.height(), b.height()) * 0.4f;
            if (Math.abs(a.centerY() - b.centerY()) > tolerance) {
                return Float.compare(a.centerY(), b.centerY());
            }
            return Float.compare(a.left, b.left);
        });
        return boxes.size() > MAX_BOXES ? new ArrayList<>(boxes.subList(0, MAX_BOXES)) : boxes;
    }

    /** Splits a connected component on blank horizontal gaps (merged text rows). */
    private static List<int[]> splitRows(boolean[] mask, int width,
                                         int minX, int maxX, int minY, int maxY) {
        List<int[]> rows = new ArrayList<>();
        int rowWidth = maxX - minX + 1;
        int gapNeeded = Math.max(2, rowWidth / 20);
        int start = -1;
        int gap = 0;
        for (int y = minY; y <= maxY; y++) {
            int filled = 0;
            for (int x = minX; x <= maxX; x++) {
                if (mask[y * width + x]) filled++;
            }
            if (filled < Math.max(1, rowWidth / 10)) {
                gap++;
                if (start >= 0 && gap >= gapNeeded) {
                    rows.add(new int[]{start, y - gap});
                    start = -1;
                    gap = 0;
                }
            } else {
                if (start < 0) start = y;
                gap = 0;
            }
        }
        if (start >= 0) rows.add(new int[]{start, maxY});
        if (rows.isEmpty()) rows.add(new int[]{minY, maxY});
        return rows;
    }

    // -----------------------------------------------------------------
    // Recognition (CTC greedy decode)
    // -----------------------------------------------------------------

    private List<Map<String, Object>> recognize(Bitmap bitmap, List<Box> boxes,
                                                AtomicBoolean cancelled) throws OcrFailure {
        List<Map<String, Object>> lines = new ArrayList<>();
        // Reuse the hot buffers across boxes instead of allocating a float[]
        // and int[] per line (up to 80 boxes per scan).
        float[] input = null;
        int[] pixels = null;
        for (Box box : boxes) {
            if (cancelled.get()) throw failure("CANCELLED", "Scan cancelled.");

            int padding = 4;
            int left = Math.max(0, (int) box.left - padding);
            int top = Math.max(0, (int) box.top - padding);
            int right = Math.min(bitmap.getWidth(), (int) Math.ceil(box.right) + padding);
            int bottom = Math.min(bitmap.getHeight(), (int) Math.ceil(box.bottom) + padding);
            if (right <= left || bottom <= top) continue;

            Bitmap crop = null;
            Bitmap scaled = null;
            try {
            crop = Bitmap.createBitmap(bitmap, left, top, right - left, bottom - top);
            int aspectWidth = Math.max(32,
                    Math.round((float) (right - left) * REC_HEIGHT / (bottom - top)));
            int inputWidth = recInputWidth > 0
                    ? recInputWidth
                    : Math.min(1024, aspectWidth);
            int targetWidth = Math.min(aspectWidth, inputWidth);
            scaled = Bitmap.createScaledBitmap(crop, targetWidth, REC_HEIGHT, true);

            int inputSize = 3 * REC_HEIGHT * inputWidth;
            if (input == null || input.length < inputSize) input = new float[inputSize];
            int plane = REC_HEIGHT * inputWidth;
            if (pixels == null || pixels.length < targetWidth * REC_HEIGHT) {
                pixels = new int[targetWidth * REC_HEIGHT];
            }
            scaled.getPixels(pixels, 0, targetWidth, 0, 0, targetWidth, REC_HEIGHT);
            for (int y = 0; y < REC_HEIGHT; y++) {
                for (int x = 0; x < inputWidth; x++) {
                    int index = y * inputWidth + x;
                    if (x >= targetWidth) {
                        // PaddleOCR normalises to [-1,1] first, then pads with
                        // zeros — so padding is 0f, not normalise(0) == -1f.
                        input[index] = 0f;
                        input[plane + index] = 0f;
                        input[2 * plane + index] = 0f;
                        continue;
                    }
                    int pixel = pixels[y * targetWidth + x];
                    input[index] = normalize((pixel & 0xFF) / 255f);                  // B
                    input[plane + index] = normalize(((pixel >> 8) & 0xFF) / 255f);    // G
                    input[2 * plane + index] = normalize(((pixel >> 16) & 0xFF) / 255f); // R
                }
            }

            try (OnnxTensor tensor = OnnxTensor.createTensor(
                    environment, FloatBuffer.wrap(input),
                    new long[]{1, 3, REC_HEIGHT, inputWidth});
                 OrtSession.Result result = recSession.run(Collections.singletonMap("x", tensor))) {

                OnnxValue value = result.get(0);
                OnnxTensor tensorValue = (OnnxTensor) value;
                long[] shape = ((TensorInfo) tensorValue.getInfo()).getShape();
                int vocab = shape.length > 0 ? (int) shape[shape.length - 1] : 0;
                FloatBuffer buffer = tensorValue.getFloatBuffer();
                float[] logits = new float[buffer.remaining()];
                buffer.get(logits);
                if (!loggedVocab && vocab > 1 && logits.length % vocab == 0) {
                    int blankHits = 0;
                    int lastHits = 0;
                    for (int offset = 0; offset < logits.length; offset += vocab) {
                        float best = Float.NEGATIVE_INFINITY;
                        int bestIndex = 0;
                        for (int i = 0; i < vocab; i++) {
                            if (logits[offset + i] > best) {
                                best = logits[offset + i];
                                bestIndex = i;
                            }
                        }
                        if (bestIndex == 0) blankHits++;
                        if (bestIndex == vocab - 1) lastHits++;
                    }
                    Log.i(TAG, "Recognition vocab=" + vocab + " labels=" + labels.size()
                            + " blankHits=" + blankHits + " spaceHits=" + lastHits);
                    loggedVocab = true;
                }

                OcrCtcDecoder.Decoded decoded = OcrCtcDecoder.decode(logits, vocab, labels);
                if (decoded.text.isEmpty()) continue;

                Map<String, Object> line = new HashMap<>();
                line.put("text", decoded.text);
                line.put("box", new float[]{box.left, box.top, box.right, box.bottom});
                line.put("confidence", decoded.confidence);
                lines.add(line);
            } catch (Exception e) {
                Log.w(TAG, "Recognition failed for one box", e);
            }
            } finally {
                if (crop != null) crop.recycle();
                if (scaled != null) scaled.recycle();
            }
        }
        return lines;
    }

    private static float normalize(float value) {
        return (value - 0.5f) / 0.5f;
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

        float height() {
            return bottom - top;
        }

        float centerY() {
            return (top + bottom) / 2f;
        }
    }
}
