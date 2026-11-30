# On-device generative vision (opt-in)

`VisionMode.localVlm` is an explicit, Android-arm64-only mode. It is never
entered by the default Auto chain and never downloads anything without the
user confirming the setup sheet.

## Model

| | Value |
|---|---|
| Model | `litert-community/gemma-4-E2B-it-litert-lm` (Gemma license) |
| File | `gemma-4-E2B-it.litertlm` (int4, image + audio input) |
| Size | 2,588,147,712 bytes (~2.41 GiB) |
| HF commit | `6e5c4f1e395deb959c494953478fa5cec4b8008f` |
| Runtime | `com.google.ai.edge.litertlm:litertlm-android:0.18.0`, CPU backend |
| Device | arm64, ≥ 8 GB RAM, ~3 GB free storage |

Why Gemma 4 E2B and not Gemma 3n E2B: the official
`google/gemma-3n-E2B-it-litert-lm` repo is gated and returns HTTP 401 without
a Hugging Face token, so an anonymous in-app download is impossible. The
`litert-community` Gemma 4 E2B build is ungated, supports image input, is
smaller, and is pinned to an immutable commit. To use Gemma 3n instead you
must supply a token/self-hosted URL and update `GemmaModelManager`'s constants
and SHA-256.

## Lifecycle

1. `VisionModeDialog` → "On-device · AI Vision (Gemma)" opens
   `GemmaModelDownloadSheet`, which checks device capability and free space.
2. `GemmaModelManager.ensureInstalled()` downloads to `<supportDir>/gemma/*.part`
   with HTTP Range resume, streams the SHA-256, then atomically renames. The
   `dataSync` foreground service keeps the process alive during the download.
   Alternatively, **Load model from file** uses the file picker to sideload an
   existing `.litertlm`: `installFromFile()` copies it into the app support
   directory (the picker's cache is temporary), enforces the exact byte size
   and the same SHA-256 pin, and only then makes it available.
3. The digest is pinned in shared preferences on the first size-checked
   download and verified on every later one. Set `GemmaModelManager.pinnedSha256`
   to a hard-coded value once you have recorded it on a trusted device.
4. `GemmaVisionExtractor` sends only the image path and the generated prompt
   over `oreamnos_gemma_vision`. `GemmaVisionRunner.kt` runs inference on a
   single daemon thread, reuses the `Engine` while the path is unchanged,
   honours per-request cancellation, and releases it on Activity destroy.
5. Output is parsed with `JsonCleaner` → `CuratedPost.fromJson`, with a
   markdown fallback. Any failure degrades to the ML Kit OCR floor.

No image bytes, prompt or model file path is ever written to logs. The model
is never bundled in the APK; only the arm64 runtime `.so` ships (other ABIs
are excluded in `build.gradle.kts`).

## Verification

`flutter build apk --debug` compiles the Kotlin runner. Device verification
requires a real arm64 device with the model installed: scan a football stats
screenshot and confirm the curated post preserves every number exactly.
