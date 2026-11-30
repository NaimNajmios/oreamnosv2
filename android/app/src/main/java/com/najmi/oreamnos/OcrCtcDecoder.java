package com.najmi.oreamnos;

import java.util.List;

/**
 * Pure CTC greedy decoder matching PaddleOCR's {@code CTCLabelDecode}.
 *
 * PP-OCRv6 exports 18,710 classes: index 0 is the CTC blank, indices 1..18708
 * are the character dictionary, and the final index is the space character
 * PaddleOCR appends. Earlier code treated the last class as blank and indexed
 * labels directly, which emitted labels[0] ('!') for every blank and dropped
 * spaces — the "random special characters" symptom.
 *
 * Kept free of Android/ONNX types so it can be unit-tested on the JVM.
 */
public final class OcrCtcDecoder {
    private OcrCtcDecoder() {}

    public static final class Decoded {
        public final String text;
        public final float confidence;

        public Decoded(String text, float confidence) {
            this.text = text;
            this.confidence = confidence;
        }
    }

    /**
     * @param logits flattened softmax probabilities, shape [steps, vocab]
     * @param vocab class count, taken from the ONNX output shape
     * @param labels character table (dict + appended space), blank is NOT included
     */
    public static Decoded decode(float[] logits, int vocab, List<String> labels) {
        if (logits == null || labels == null || vocab <= 1 || logits.length < vocab) {
            return new Decoded("", 0f);
        }
        if (logits.length % vocab != 0) {
            return new Decoded("", 0f);
        }

        int steps = logits.length / vocab;
        StringBuilder text = new StringBuilder();
        int previous = -1;
        double totalProbability = 0.0;
        int emitted = 0;

        for (int step = 0; step < steps; step++) {
            int offset = step * vocab;
            float best = Float.NEGATIVE_INFINITY;
            int bestIndex = 0;
            for (int i = 0; i < vocab; i++) {
                if (logits[offset + i] > best) {
                    best = logits[offset + i];
                    bestIndex = i;
                }
            }

            if (bestIndex == 0) {
                // CTC blank: ignored, but still breaks repeat collapsing.
                previous = 0;
                continue;
            }
            if (bestIndex != previous) {
                int labelIndex = bestIndex - 1;
                if (labelIndex < labels.size()) {
                    text.append(labels.get(labelIndex));
                    totalProbability += best;
                    emitted++;
                }
            }
            previous = bestIndex;
        }

        float confidence = emitted == 0 ? 0f : (float) (totalProbability / emitted);
        return new Decoded(text.toString().trim(), confidence);
    }
}
