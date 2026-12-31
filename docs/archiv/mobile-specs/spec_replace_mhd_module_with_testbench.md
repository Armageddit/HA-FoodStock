# Spec: Replace MHD Module with Working Testbench Camera & OCR

## Problem
Old MHD camera/OCR in `scan_page.dart` is broken on S9+ (no live preview, bad ROI, HAL3 errors, mock OCR only).

## Solution (per user instruction)
Replace broken MHD module with verified `ocr_testbench_page.dart` pipeline:
- `CameraController` (`ResolutionPreset.medium`, `jpeg`) + live `CameraPreview`
- Real `google_mlkit_text_recognition.TextRecognizer()` instead of mock `scanImage`
- `img.bakeOrientation()` before crop + ROI (80% W / 29% H centered)
- System-camera fallback via `ImagePicker`
- Auto-fill `_mhdDay/_Month/_Year` after parse

## Removal from scan_page.dart (old broken parts)
- `_mhdCameraController`, `_ensureMhdCameraController`, `_disposeMhdCameraController`
- `_captureMhdPhotoIntegrated()` + `_saveFrameImage()` + `_cropToRoi()`
- HAL3 timeout/retry logic (`channel-error` handling, 15s/20s timeouts)
- `_startMhdCamera()` / camera-switching logic for MHD phase

## Integration from ocr_testbench_page.dart
- Use `_initCamera()` pattern: `availableCameras()` → back camera → `CameraController` → init → `CameraPreview`
- Use `_processImageForOcr()` pattern: decode → bakeOrientation → crop/full → `TextRecognizer().processImage()` → parse date → setState
- Keep `ScanPhase.mhd` / `ScanPhase.done` for UX flow

## UX / Preview
- Live preview visible BEFORE capture (CameraPreview in Stack with ROI overlay)
- Photo button triggers capture → OCR → date fill
- Preview + button vanish after capture (per UX rule); captured image shown in form
- System-camera button visible only on error

## Implementation steps (Hephaistos)
1. Remove old MHD camera code from `scan_page.dart`
2. Add `CameraController` init + `dispose` in MHD phase
3. Replace `_captureMhdPhotoIntegrated` with testbench photo + OCR pipeline
4. Wire `onPressed` for photo button to new capture method
5. Build release APK (`flutter build apk --release --split-per-abi` for arm64-v8a)
6. Deploy to S9+ (`adb install -r`), verify live preview + OCR + date fields

## No new packages needed
Only existing: `camera`, `image`, `google_mlkit_text_recognition`, `permission_handler`, `path_provider`

## Completion
S9+ shows live MHD preview, takes photo, runs OCR, fills MHD date. User reports resolved.
