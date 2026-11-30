# PP-OCRv6 small — first-use download

No model binaries are bundled in the APK. On the first **On-device · PP-OCRv6**
scan, `lib/data/services/local_ocr_model_manager.dart` downloads and SHA-256
verifies the following Apache-2.0 files into the app support directory, then
passes their paths to `LocalOcrRunner` over `oreamnos_local_ocr`:

| File | Source | SHA-256 |
|---|---|---|
| det.onnx | `PaddlePaddle/PP-OCRv6_small_det_onnx` (`inference.onnx`, 9.42 MB) | `d73e0058b7a8086bbd57f3d10b8bcd4ff95363f67e06e2762b5e814fe9c9410e` |
| rec.onnx | `PaddlePaddle/PP-OCRv6_small_rec_onnx` (`inference.onnx`, 20.18 MB) | `5435fd747c9e0efe15a96d0b378d5bd157e9492ed8fd80edf08f30d02fa24634` |
| ocr_labels.txt | parsed from `PP-OCRv6_small_rec_onnx/inference.yml` `character_dict` (18,708 entries) plus the space class PaddleOCR appends → 18,709 lines, blank at 18,709 | regenerated on device; length + trailing-space marker checked |

Attribution: PaddlePaddle PP-OCRv6, Apache-2.0. Keep this note in any
distributed build.

Runtime: `com.microsoft.onnxruntime:onnxruntime-android:1.22.0`.
Detection input `x` (NCHW, dynamic H/W, multiple of 32, max side 960);
recognition input `x` `[1,3,48,width]` (width is dynamic; PaddleOCR's default is 320),
output `[1,T,18710]` — already softmaxed probabilities. The vocabulary comes
from the ONNX output shape: class **0 is the CTC blank**, classes 1..18708 are
the 18,708 dict chars, and class 18,709 is the space PaddleOCR appends. The
decoder maps class `i` to `labels[i-1]` and skips class 0. A cached label file
from before the space-class fix is rejected on the next scan.

If the upstream model files change, update the URLs/hashes in
`local_ocr_model_manager.dart` and re-run the device golden scan test.
