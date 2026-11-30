package com.najmi.oreamnos;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;

import java.util.Arrays;
import java.util.List;

import org.junit.Test;

/** JVM tests for the PaddleOCR-compatible CTC decode mapping. */
public class OcrCtcDecoderTest {
    private static final List<String> LABELS = Arrays.asList("A", "B", " ", "?");

    private static float[] steps(int vocab, int[] winners, float[] probabilities) {
        float[] logits = new float[winners.length * vocab];
        for (int step = 0; step < winners.length; step++) {
            logits[step * vocab + winners[step]] = probabilities[step];
        }
        return logits;
    }

    @Test
    public void blankIsClassZeroAndLabelsAreShiftedByOne() {
        // 1 -> labels[0]='A', 2 -> 'B', 3 -> space, 4 -> '?'; 0 is ignored.
        float[] logits = steps(5,
                new int[]{1, 0, 2, 2, 3, 4},
                new float[]{0.9f, 0.99f, 0.8f, 0.8f, 0.7f, 0.6f});

        OcrCtcDecoder.Decoded decoded = OcrCtcDecoder.decode(logits, 5, LABELS);

        assertEquals("AB ?", decoded.text);
        assertEquals(0.75f, decoded.confidence, 0.0001f);
    }

    @Test
    public void blankBreaksRepeatedCharacterCollapsing() {
        float[] logits = steps(5,
                new int[]{1, 0, 1},
                new float[]{1f, 1f, 1f});

        assertEquals("AA", OcrCtcDecoder.decode(logits, 5, LABELS).text);
    }

    @Test
    public void lastClassIsSpaceNotBlank() {
        float[] logits = steps(5, new int[]{1, 3, 2}, new float[]{0.5f, 0.5f, 0.5f});

        assertEquals("A B", OcrCtcDecoder.decode(logits, 5, LABELS).text);
    }

    @Test
    public void malformedLogitsAreRejected() {
        OcrCtcDecoder.Decoded decoded = OcrCtcDecoder.decode(new float[7], 5, LABELS);
        assertTrue(decoded.text.isEmpty());
        assertEquals(0f, decoded.confidence, 0f);
    }
}
