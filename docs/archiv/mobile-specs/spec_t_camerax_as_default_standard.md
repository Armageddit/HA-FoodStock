# Specification: CameraX as Default Backend Standard for the App

## 1. Executive Summary

The user report correctly identifies that the old Camera2/Camera Android backend freezes on Android 16 (Samsung S25 Ultra) due to HAL3 Buffer Starvation & Pigeon Deadlock. CameraX must become the permanent standard backend for the `camera` plugin, replacing the unstable Camera2 implementation. This specification provides the analysis and migration plan.

## 2. Current State Analysis

### 2.1 Pubspec Dependencies (Current)
- `camera: ^0.10.5+5` — the legacy camera plugin version
- No `camera_android_camerax` dependency explicitly declared
- Backend is `camera_android` (Camera2-based), which is unstable on Android 16

### 2.2 Camera Plugin Version Evolution
| Version | Key Change | Android Backend |
|---------|-----------|----------------|
| `camera <= 0.10.x` | `camera_android` (Camera2) | Camera2 — unstable on Android 16 |
| `camera 0.11.0` | **Endorsed plugin model** introduced | Auto-uses `camera_android_camerax` |
| `camera 0.12.1` (latest) | Default Android package = `camera_android_camerax` | CameraX |

### 2.3 `camera_android_camerax` Package (0.7.5+1)
- **Purpose**: Android implementation of the `camera` plugin using the CameraX library
- **Provides**: Full `takePicture()` support via `imageCapture!.takePicture(systemServicesManager)`
- **Dependencies**: `camera_platform_interface ^2.14.0`, `async ^2.5.0`, `stream_transform ^2.1.0`
- **Limitations**: 
  - 240p video resolution unsupported (falls back to 480p)
  - Video stream options silently ignored
  - Requires `FOREGROUND_SERVICE_CAMERA` permission on Android 14+ for background streaming
  - NV21 image format support available

### 2.4 How the Endorsed Plugin Model Works
Starting with `camera 0.11.0`, the `camera` package auto-detects and uses `camera_android_camerax` on Android when both are present. The plugin's `pubspec.yaml` sets:
```yaml
android:
  default_package: camera_android_camerax
```
This means simply updating `camera: ^0.11.0` and ensuring `camera_android_camerax` is available will switch the backend to CameraX automatically.

## 3. Requirements for CameraX as Permanent Standard

### 3.1 pubspec.yaml Changes
1. **Update `camera` dependency**: `camera: ^0.11.0` (or latest `^0.12.1`)
2. **Add explicit `camera_android_camerax` dependency** (optional but recommended for clarity):
   ```yaml
   dependencies:
     camera: ^0.12.1
     # camera_android_camerax is automatically included via endorsement,
     # but explicit dependency makes intent clear
   ```
3. **Remove explicit `camera_android` if present** — it conflicts with the CameraX endorsement

### 3.2 Android Manifest Changes
No additional manifest edits required beyond what the plugin already handles:
- `WRITE_EXTERNAL_STORAGE` permission is already included by the plugin for saving images on Android 10 and below
- On Android 14+, add `FOREGROUND_SERVICE_CAMERA` if background image streaming is needed

### 3.3 Dart Code Changes — Minimal
The `CameraController`, `CameraPreview`, and `takePicture()` API **remain exactly the same**. The only code change needed is the dependency update. No API changes are required because:

- `CameraController` is the same class, just backed by CameraX internally
- `CameraPreview` widget works identically
- `takePicture()` returns `Future<XFile>` — fully supported in `camera_android_camerax`
- All existing code using the `camera` package continues to work

### 3.4 Photo Capture with CameraX (`takePicture()`)
The `takePicture()` workflow in `camera_android_camerax`:

```dart
// This is the same API call — no code change needed
final XFile picture = await _controller.takePicture();

// Under the hood, camera_android_camerax calls:
// 1. _bindUseCaseToLifecycle(imageCapture!, cameraId)
// 2. Set flash mode if configured
// 3. Set target display rotation
// 4. imageCapture!.takePicture(systemServicesManager) → returns file path
// 5. Return XFile(picturePath)
```

**Why the previous `MobileScanner` attempt failed**: `MobileScanner` does NOT implement `takePicture()` — it's a barcode scan stream only. The `camera_android_camerax` package provides the real CameraX `ImageCapture` use case with proper `takePicture()` implementation.

## 4. Migration Plan — Step-by-Step

### Phase 1: Dependency Update (Day 1)
```bash
# In the project root
flutter pub add camera:^0.12.1
# This will also pull in camera_android_camerax 0.7.5+1 automatically
```

### Phase 2: Verify No Conflicting Dependencies
- Ensure `camera_android` is NOT explicitly listed (or is removed)
- Run `flutter pub outdated` to check for constraint conflicts
- Verify the effective dependency tree uses `camera_android_camerax`

### Phase 3: Clean Build and Test
```bash
flutter clean
flutter pub get
flutter build apk --target-platform android-arm64
```
- Test on Android 16 device (Samsung S25 Ultra)
- Verify camera preview renders without freezing
- Test `takePicture()` — should complete without `CameraException(channel-error)`

### Phase 4: UI/UX Validation
- Confirm the camera Switch (`_useCameraX`) is now the default/only path
- Ensure no regression in existing camera UIs
- Test both rear and front cameras on Android 16

### Phase 5: Rollback Plan (if needed)
If CameraX causes issues, revert `camera` to `^0.10.5+5` and the `camera_android` backend reactivates automatically.

## 5. Risks and Mitigations

| Risk | Likelihood | Impact | Mitigation |
|------|-----------|--------|-----------|
| CameraX introduces new crashes on specific devices | Medium | High | Test on multiple Android versions (14, 15, 16); the `camera_android_camerax` package has 0.7.5+1 with many stability fixes |
| `takePicture()` behaves differently | Low | Medium | The API is identical; only internal implementation changes |
| Existing code breaks due to endorsement model | Low | Medium | The endorsement is backward-compatible; `camera 0.11.0+` is designed as a drop-in replacement |
| Permission changes required | Low | Low | Plugin already includes `WRITE_EXTERNAL_STORAGE`; only `FOREGROUND_SERVICE_CAMERA` needed for background streaming |

## 6. Decisions and Findings

1. **CameraX is the correct permanent standard** — the user's report is valid; Camera2 freezes on Android 16, CameraX stabilizes it.

2. **No code changes required** — the `CameraController`, `CameraPreview`, and `takePicture()` API are identical. Only dependency updates are needed.

3. **Update `camera` to `^0.11.0+`** — this triggers the endorsed plugin model that auto-uses `camera_android_camerax` on Android.

4. **Explicit `camera_android_camerax` dependency is optional** but recommended for clarity and to make the intent explicit.

5. **The previous `MobileScanner` attempt was misguided** — `MobileScanner` has no `takePicture()`; it's barcode-stream-only. `camera_android_camerax` provides the real CameraX `takePicture()` via `ImageCapture`.

6. **Build after updating** — always run `flutter clean && flutter pub get` after dependency changes to ensure the plugin registrant is regenerated with the new backend.

## 7. Files to Modify (non-production code changes only)

- `pubspec.yaml` — update `camera` constraint and optionally add `camera_android_camerax`
- No Dart source files need modification for the backend switch
- No AndroidManifest changes needed (plugin handles permissions)
- The specification document itself: `spec_t_camerax_as_default_standard.md`