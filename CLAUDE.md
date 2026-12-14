# CLAUDE.md: Pose Capture (Flutter + native Kotlin, built in the cloud)

This file sets how Claude works on this project. The full product requirements are in
**`prompt.md`**: build them milestone by milestone (prompt.md section 12), one working
milestone at a time.

## 1. The setup rule: nothing heavy on the laptop

- The laptop has only **Git** and **VS Code**. There is **no Flutter SDK, no Android SDK/Studio,
  no Java/Gradle**. Don't ask the user to install them, and don't run `flutter`, `dart` or `gradle` locally.
- **GitHub Actions builds everything**: `flutter analyze`, `flutter test`, and the Android APK.
  A push to `main` is how code gets compiled and tested.
- The user tests the APK on a real Android phone (downloaded from the run's Artifacts), not an emulator.
  prompt.md requires real-device testing: never claim a feature works until the user has tried it on the phone.
- A 5–10 minute build per change is accepted.
- **Android only**: no Windows, iOS or web builds.

## 2. Repository layout

```
prompt.md                     product requirements (source of truth)
lib/                          Flutter/Dart app (see section 3)
test/                         unit tests for the pure-Dart logic
packages/pose_native/         LOCAL FLUTTER PLUGIN with all native Kotlin code
  pubspec.yaml                  (flutter.plugin.platforms.android: package + pluginClass)
  lib/                          Dart API of the plugin (MethodChannel / EventChannel)
  android/build.gradle(.kts)    MediaPipe / CameraX / LiteRT dependencies live HERE
  android/src/main/kotlin/...   camera, inference, frame pipeline
pubspec.yaml                  app; depends on pose_native via `path: packages/pose_native`
.github/workflows/build.yml
.github/scripts/run_and_report.sh
.gitattributes                *.sh text eol=lf
README.md                     plain language: what it does, files table, how to get the app
```

- **The app's own `android/` folder is NOT committed.** CI generates it with
  `flutter create --platforms=android .` and patches it with `sed` (minSdk, app label, permissions).
  All native code and native dependencies go in the **local plugin** (`packages/pose_native/`), which is
  committed in full. This keeps the generated folder disposable and the Kotlin code in one place.
- **Model files** (`*.task`, `*.tflite`) are **not committed**. The workflow downloads them into the
  plugin's or app's assets before building. Keep the URLs in the workflow, and verify each URL works
  before relying on it.
- Don't commit recordings, sample videos or exports unless the user asks.

## 3. Architecture

- **Native Kotlin (in the plugin)** does the heavy work, off the UI thread: CameraX preview + analysis,
  MediaPipe Pose Landmarker (Lite by default, Full as an option), optional hand/face modules,
  GPU delegate with CPU fallback.
- **Flutter ↔ Kotlin**: a MethodChannel for commands (start/stop, settings) and an EventChannel for
  per-frame results (landmarks, timestamps, FPS). Send compact data (lists of numbers), not images.
- **Camera preview on the Flutter side**: a Flutter `Texture` or an Android `PlatformView` hosting CameraX
  `PreviewView`. Choose one, write down why in the README, and keep the skeleton overlay a Flutter `CustomPainter`.
- **Pure-Dart logic files** (no widgets), each with tests in `test/`: person tracker / ID association,
  joint angles, rule-based activity and gesture recognition over frame sequences, JSONL/CSV/JSON exporters,
  session metadata. CI tests stand in for a local compiler.
- **Pages** (one file each): Live Capture, Recording Dashboard, History, Recording Details, Settings
  (prompt.md section 9).
- Recording writes **incrementally** (append JSONL per frame) and uses a monotonic clock for `timestamp_ms`
  plus an ISO 8601 wall clock. Never fabricate frames, detections or timestamps (prompt.md sections 6 and 13).
- Lock to portrait unless a milestone needs landscape; the overlay must line up with the preview.

## 4. Writing code without a local compiler

Every mistake costs a 10-minute round trip, so check before pushing:

1. **Current Dart package versions**: `curl -s https://pub.dev/api/packages/<name>` gives `latest.version`
   and SDK constraints. Set pubspec `environment:` to match.
2. **Current Android library versions** (MediaPipe, CameraX, LiteRT) from Google Maven:
   `curl -s https://dl.google.com/android/maven2/<group/as/path>/group-index.xml`
   (e.g. `com/google/mediapipe`, `androidx/camera`). Use what it lists; don't guess.
3. **Check real APIs before using them**: download Dart package source from
   `https://pub.dev/api/packages/<name>/versions/<v>/archive.tar.gz` into the scratchpad, or read the official
   MediaPipe Android docs and samples for the Kotlin API. Confirm class and method names, minSdk and permissions.
4. Write native plugin build files by copying the structure of a current, real Flutter plugin
   (e.g. download `camera_android_camerax` from pub.dev and read its `android/build.gradle`).
5. **Trace every test by hand** against the code before pushing.
6. Prefer explicit code over subtle language rules (e.g. `final x = y!;` and then use `x`).

## 5. The build (GitHub Actions)

Jobs: `test` (pub get → analyze → test) → `android` (generate project → download models → build APK).
Every important step runs through `run_and_report.sh`, so a failure's error text is posted as an
**annotation**. Annotations can be read through the public API without signing in; full logs can't.

### Watching a build and reading errors (public repo, no `gh`, no login)

```bash
R=https://api.github.com/repos/<owner>/<repo>
curl -s "$R/actions/runs?per_page=1"                 # id, status, conclusion, head_sha
curl -s "$R/actions/runs/<run_id>/jobs"              # which job/step failed + job ids
curl -s "$R/check-runs/<job_id>/annotations"         # the error text from run_and_report.sh
```
Wait for a run with a background loop (poll every **90 s** until `completed`), not foreground sleeps.
Without a token GitHub allows only **60 API calls per hour** per IP; polling faster locks you out for up to an hour.
If a build fails, read the annotation, fix it, push again, then tell the user what was wrong.
If the repo is private, these calls need a token: ask the user before setting one up.

### `.github/workflows/build.yml` (template)

```yaml
name: Build

on:
  push:
    branches: [main]
  pull_request:
  workflow_dispatch:

defaults:
  run:
    shell: bash

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v5
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
          cache: true
      - run: flutter --version
      - run: bash .github/scripts/run_and_report.sh flutter pub get
      - run: bash .github/scripts/run_and_report.sh flutter analyze --no-fatal-infos --no-fatal-warnings
      - run: bash .github/scripts/run_and_report.sh flutter test

  android:
    needs: test
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v5
      - uses: actions/setup-java@v5
        with:
          distribution: temurin
          java-version: "17"
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
          cache: true
      - name: Generate Android project files
        run: |
          flutter create --platforms=android --project-name pose_capture --org com.posecapture .
          sed -i -E 's/minSdk = flutter\.minSdkVersion/minSdk = maxOf(flutter.minSdkVersion, 24)/' android/app/build.gradle.kts || true
          sed -i 's/android:label="pose_capture"/android:label="Pose Capture"/' android/app/src/main/AndroidManifest.xml || true
          # Android lint crashes on release builds (tool bug): skip it
          sed -i -E 's/^android \{/android {\n    lint { checkReleaseBuilds = false; abortOnError = false }/' android/app/build.gradle.kts
          # no R8 shrinking in release: it breaks ML libraries that load classes by name
          sed -i -E 's/^( *)signingConfig = signingConfigs\.getByName\("debug"\)/&\n\1isMinifyEnabled = false\n\1isShrinkResources = false/' android/app/build.gradle.kts
          grep -q "isMinifyEnabled = false" android/app/build.gradle.kts || { echo "::error::Could not turn off minify"; exit 1; }
      - name: Download AI models
        run: |
          mkdir -p packages/pose_native/android/src/main/assets
          # verify these URLs before relying on them
          curl -fL -o packages/pose_native/android/src/main/assets/pose_landmarker_lite.task \
            https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_lite/float16/latest/pose_landmarker_lite.task
          curl -fL -o packages/pose_native/android/src/main/assets/pose_landmarker_full.task \
            https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_full/float16/latest/pose_landmarker_full.task
      - name: Build APK
        run: bash .github/scripts/run_and_report.sh flutter build apk --release
      - uses: actions/upload-artifact@v4
        with:
          name: pose-capture-android-apk
          path: build/app/outputs/flutter-apk/app-release.apk
```

### `.github/scripts/run_and_report.sh`

```bash
#!/usr/bin/env bash
# Run a command. If it fails, post the important part of its output as a
# GitHub annotation (readable through the public API), then fail the step.
set -o pipefail
log=$(mktemp)
"$@" 2>&1 | tee "$log"
code=${PIPESTATUS[0]}
if [ "$code" -ne 0 ]; then
  # long lines (stack traces) are cut to 300 characters so the message fits
  msg=$( (grep -niE -A2 "error|What went wrong|FAILURE|Exception|failed for task|Expected:|Actual:" "$log" | head -80
          echo '--- last lines ---'
          tail -n 40 "$log") | cut -c1-300 | sed 's/%/%25/g; s/\r//g' | awk 'BEGIN{ORS="%0A"}{print}')
  echo "::error title=$* failed::$msg"
fi
exit "$code"
```

### Known build gotchas

- **Same signing key every build**: commit a public debug keystore at `.github/signing/debug.keystore`
  (PKCS12, password `android`, alias `androiddebugkey`; copied from the BookTextFinder project) and copy it to
  `~/.android/debug.keystore` before `flutter build apk`. Otherwise each build has a new random key and the phone
  refuses to install the update over the old app. Never use this key for the Play Store.
- Working native reference on this phone (Realme): `..\..\Text_apk\BookTextFinder` (Kotlin, CameraX,
  ML Kit text-recognition 16.0.1, **debug** APK). Compare with it when camera/OCR misbehaves.
- **R8 breaks Google ML Kit / MediaPipe / Firebase-style libraries** (they find parts by class name):
  the APK builds fine but every call fails on the phone with `NullPointerException ... getClass() on a null
  object reference` and obfuscated names like `vg2.<init>`. The workflow sets `isMinifyEnabled = false` and
  `isShrinkResources = false` in the release build type (and fails if that edit did not apply).
- **Never swallow errors on live/streamed paths**: show the last error on screen, so a phone test reveals it.
- **Android lint crashes** in release builds (`lintVitalAnalyzeRelease`, `NoSuchMethodError ... JavaDocParser`):
  a tool bug. The workflow turns off release lint with `lint { checkReleaseBuilds = false }`.
- **CameraX** needs minSdk ≥ 24; **MediaPipe Tasks Vision 1.3.0 needs minSdk 28**, so the workflow sets 28.
- MediaPipe models must not be compressed in the APK: set `androidResources { noCompress += "task" }`
  (or the equivalent) in the plugin's or app's Gradle config.
- If R8 reports missing classes from MediaPipe/LiteRT, add `-dontwarn`/`-keep` rules
  (the plugin's `consumer-rules.pro`).
- Releases are signed with the debug key (fine for sideloading). Play Store needs a keystore
  stored as a GitHub secret.

## 6. Git

- Pushing to `main` is how code gets built and tested. Commit and push when a change is ready to try,
  and say so in the reply.
- Add files by path (`git add lib test packages ...`), not `git add .`, so recordings or data don't slip in.

## 7. Talking to the user

- Plain language, no jargon. When explaining options, setup or limits, **use a table**
  (what / size / needed? / why; or feature / possible? / how-limits).
- Before each milestone, list what will and won't be possible (prompt.md section 13: identify unsupported
  features before promising them).
- Say clearly what was run and verified and what wasn't (e.g. "built on GitHub, not tried on a phone yet").
- After a push, report the build result. On success, say exactly where to download the APK.

---

## Project status

| Milestone (prompt.md section 12) | Status |
|---|---|
| 1. Camera preview + MediaPipe Pose + single-person skeleton | launch crash fixed (R8 vs Flogger); opens on CI emulator; waiting for phone test |
| 2. Multi-person + persistent IDs | not started |
| 3. RECORD/STOP, timestamps, JSONL | not started |
| 4. Gestures, activities, timelines | not started |
| 5. Hands/face, performance, model variants, history/export | not started |
| 6. Animation-ready data, Python Blender/BVH converter | not started |

Update this table as milestones are finished.
