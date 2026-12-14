# Pose Capture

An Android app that uses the phone's camera to find people's body positions (pose) **on the phone itself**:
no internet and no cloud AI. The goal is to record body movement as data that can later drive 3D animation.

Full requirements: [prompt.md](prompt.md).

## What works so far (Milestone 1)

| Feature | Status |
|---|---|
| Rear camera live preview | built, waiting for a phone test |
| MediaPipe Pose (33 body points) running on the phone | built, waiting for a phone test |
| Skeleton drawn over the person, can be turned on/off | built, waiting for a phone test |
| People count, frames per second, time per frame | built, waiting for a phone test |
| Switch Lite / Full model, GPU on/off (falls back to CPU automatically) | built, waiting for a phone test |
| Recording, IDs, gestures, history, export | later milestones |

**Phone needed:** Android 9 or newer (the MediaPipe library requires it).

## How to get the app

There's nothing to install on the computer. GitHub builds the app:

1. Every push to `main` starts a build under the repository's **Actions** tab (5–10 minutes).
2. Open the finished run, scroll to **Artifacts**, download **pose-capture-android-apk** (a zip).
3. Unzip it, copy `app-release.apk` to the phone, open it and allow installing from this source.
4. On first start, allow camera access.

## Files

| Path | What it is |
|---|---|
| `prompt.md` | Product requirements |
| `lib/main.dart` | App start, theme, portrait lock |
| `lib/pages/live_capture_page.dart` | Live Capture screen |
| `lib/widgets/skeleton_painter.dart` | Draws the skeleton over the preview |
| `lib/pose/landmarks.dart` | The 33 body point names and the bones between them |
| `lib/pose/pose_frame.dart` | Reads the data sent from the native side for each frame |
| `lib/pose/overlay_mapping.dart` | Lines up skeleton points with the cropped preview |
| `test/` | Automatic tests for the logic above (run by GitHub) |
| `packages/pose_native/` | Native Android (Kotlin) part: camera + AI |
| `packages/pose_native/android/src/main/kotlin/.../CameraPipeline.kt` | Camera, frame rate limit, sends results to Flutter |
| `packages/pose_native/android/src/main/kotlin/.../PoseEngine.kt` | Loads the model, runs MediaPipe, GPU with CPU fallback |
| `packages/pose_native/android/src/main/kotlin/.../PoseNativePlugin.kt` | Connects Flutter to the Kotlin code |
| `.github/workflows/build.yml` | The cloud build: test, then build the APK |

The app's own `android/` folder is not stored here: the build creates it fresh each time.
The AI model files are also downloaded during the build, not stored here.

## Design notes

**Camera preview: Android view (PlatformView) instead of a Flutter Texture.**
The preview is CameraX's own `PreviewView`, shown inside Flutter. CameraX then handles camera rotation and
scaling itself, which removes a common source of bugs. Its "fill centre" scaling is copied in
`overlay_mapping.dart`, so the skeleton (a Flutter `CustomPainter`) lands on the right spot.
The preview and the AI both use a 4:3 camera image, and the screen shows a 3:4 portrait box, so nothing is cut off.

**AI runs on a separate, smaller image.** The preview uses the camera's normal resolution; the AI gets a
480×640 copy. This keeps inference fast without making the preview blurry.

**Timing is real.** Each result carries the camera's own frame timestamp and a frame number that counts only frames
actually processed. Frames the AI skips are never filled in.

**Coordinates.** Image points: x and y from 0 to 1 across the upright camera image; z is relative depth
(not a real distance). World points: estimated metres around the hip centre. They're estimates, not room measurements.
