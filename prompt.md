# Project: Android AI Human Motion Capture & Behaviour Recorder

## 1. Project Objective

Build a native-quality Android application using Flutter and Dart that uses the smartphone's camera and on-device AI/ML models to detect, track, and record human body movements, poses, gestures, and activities in real time.

The primary purpose of this application is to capture real-world human movement and convert it into structured motion data that can later be used for 3D character animation, motion reconstruction, and digital human simulation.

The application should work completely offline after installation.

**Critical requirement:** All AI inference, pose estimation, gesture detection, tracking, and motion recording must happen locally on the Android phone. Do not use cloud AI APIs, remote inference servers, or subscription-based AI services.

The AI models should be packaged with the application or downloaded once and stored locally, then executed directly on the phone.

## 2. Technology Stack

Use the following technologies:

- Frontend: Flutter + Dart.
- Platform: Android only.
- Native Android integration: Kotlin.
- Camera: Android CameraX.
- Human pose estimation: Google MediaPipe Pose Landmarker.
- Hand tracking: MediaPipe Hand Landmarker (optional module).
- Face tracking: MediaPipe Face Landmarker (optional module).
- Custom ML inference: LiteRT / TensorFlow Lite where appropriate.
- Multi-person tracking: Implement persistent person-ID association using bounding boxes, pose landmarks, and temporal tracking.
- Local storage: JSON / JSONL files.
- Export formats: JSON, JSONL, CSV, and eventually BVH.
- No cloud dependencies.

Prefer native Android integration for computationally intensive camera and AI processing. Flutter should communicate with the native Kotlin processing layer through platform channels or an appropriate plugin architecture.

## 3. Camera and Live Detection

The application must provide a live camera preview.

Required functionality:

1. Access the Android rear camera.
2. Display real-time camera footage.
3. Detect multiple people within the camera frame.
4. Draw a skeleton overlay on each detected person.
5. Display body landmark positions.
6. Assign a unique tracking ID to each detected person.
7. Maintain the same ID while the person moves around.
8. Handle people temporarily disappearing or becoming occluded.
9. Display the number of currently detected people.
10. Allow users to enable or disable skeleton overlays.

Use MediaPipe Pose Landmarker with its configurable multi-pose detection capability.

Start with the Lite model variant and provide an option to benchmark the Full model variant.

Do not assume that the number of detected poses automatically provides persistent identity tracking. Implement a separate tracking and identity-association layer.

## 4. Human Body Pose Detection

Detect and record the 33 standard MediaPipe body landmarks.

For every detected person, capture:

- Nose.
- Eyes and ears.
- Shoulders.
- Elbows.
- Wrists.
- Fingers and hand-related landmarks where available.
- Hips.
- Knees.
- Ankles.
- Heels.
- Foot index points.

For each landmark, record:

- X coordinate.
- Y coordinate.
- Z coordinate.
- Visibility confidence.
- Presence confidence, when available.

Capture both normalized image coordinates and 3D world landmarks.

Preserve the coordinate-system information in the exported data.

Do not interpret estimated 3D coordinates as accurate physical room measurements.

## 5. Human Gesture and Behaviour Recognition

The application should support recording body movements and identifying basic gestures and activities.

Implement an initial rule-based gesture and activity recognition system using landmark positions, joint angles, and temporal movement patterns.

Initial gestures and activities:

- Standing.
- Walking.
- Running.
- Sitting.
- Standing up.
- Bending forward.
- Raising left hand.
- Raising right hand.
- Raising both hands.
- Waving.
- Pointing.
- Turning left.
- Turning right.
- Squatting.
- Jumping.
- Picking up an object (only when supported by sufficient visual evidence).

Gesture and activity recognition must operate on sequences of frames, not just individual frames.

Store the detected activity with:
- Person ID.
- Activity label.
- Start timestamp.
- End timestamp.
- Confidence score.

Do not claim that an action has been recognized when the evidence is insufficient. Allow an unknown or unclassified activity state.

## 6. Recording System

Provide a prominent RECORD and STOP button.

When RECORD is pressed:

1. Start capturing camera frames.
2. Start AI pose estimation.
3. Start person tracking.
4. Start gesture and activity analysis.
5. Record timestamps for every processed frame.
6. Save the detected body landmarks.
7. Save person IDs.
8. Save detected gestures and activities.
9. Save confidence values.
10. Store all data locally.

Recording must continue until the user presses STOP.

The recording system must support:
- Pause and resume.
- Recording duration.
- Actual processing FPS.
- Number of detected people.
- Recording file size.
- Session metadata.

Use a monotonic clock for elapsed recording time.

Store:
- Relative timestamp in milliseconds.
- Wall-clock timestamp in ISO 8601 format.
- Frame sequence number.

Do not fabricate missing frames or timestamps if inference drops frames.

## 7. Multi-Person Tracking

Support multiple people in the same camera frame.

The user should be able to record several people simultaneously.

Each person must have a persistent ID.

Example:

Person 001:
- Walking.
- Raising right hand.
- Turning left.

Person 002:
- Standing.
- Sitting.
- Waving.

Person 003:
- Walking.
- Bending forward.

Maintain separate motion records for every tracked person.

Handle temporary occlusion, people entering and leaving the frame, and ID reassignment carefully.

If identity cannot be reliably maintained, mark the tracking uncertainty instead of silently merging two people.

## 8. Data Export

The primary output must be structured JSONL data.

Every processed frame should have its own JSON object.

Suggested structure:

{
  "session_id": "REC_001",
  "frame_number": 32,
  "timestamp_ms": 1066,
  "wall_clock": "2026-12-14T10:30:01.066Z",
  "people": [
    {
      "person_id": 1,
      "tracking_confidence": 0.95,
      "activity": "walking",
      "gestures": [
        {
          "name": "right_hand_raised",
          "confidence": 0.94
        }
      ],
      "landmarks": [
        {
          "name": "left_shoulder",
          "x": 0.32,
          "y": 0.21,
          "z": -0.04,
          "visibility": 0.98
        }
      ]
    }
  ]
}

This is a conceptual schema. Implement the complete landmark collection and consistent metadata.

Also provide:

- Session metadata JSON.
- Per-person motion JSON.
- JSONL frame sequence.
- CSV landmark export.

Keep the data structured so it can later be converted into skeletal animation.

## 9. Application Interface

Create a clean, modern, professional Android application.

Required screens:

### A. Live Capture
- Live camera preview.
- Skeleton overlays.
- Person tracking IDs.
- People counter.
- Current FPS.
- RECORD / STOP controls.

### B. Recording Dashboard
- Recording duration.
- Detected people.
- Current activity per person.
- Recording status.
- Pause / Resume.

### C. Recording History
- List of previous recordings.
- Recording date and duration.
- Number of people detected.
- Open recording details.
- Delete recording.

### D. Recording Details
- Individual person selection.
- Gesture timeline.
- Activity timeline.
- Landmark data summary.
- Export options.

### E. Settings
- Pose model selection: Lite / Full.
- Maximum number of people to detect.
- Target processing FPS.
- Camera resolution.
- Skeleton overlay toggle.
- Gesture detection toggle.
- Hand tracking toggle.
- Face tracking toggle.
- Storage location.

## 10. Performance and On-Device AI Requirements

The application must prioritize real-time performance.

Requirements:

- Run all inference locally.
- No internet requirement after installation.
- Optimize inference resolution independently from camera preview resolution.
- Use GPU acceleration where supported and beneficial.
- Provide CPU fallback.
- Avoid blocking the Flutter UI thread.
- Use efficient frame buffers.
- Manage Android camera lifecycle correctly.
- Monitor memory consumption and thermal throttling.
- Save recording data incrementally to prevent data loss.

Target performance:
- Initially target 15–30 processed FPS.
- Benchmark one, two, three, and five simultaneous people.
- Do not guarantee a fixed FPS without device benchmarking.
- Make the processing frame rate configurable.

Do not run body pose, hand pose, and face detection for every person simultaneously by default. Implement these as optional processing modules to control device load.

## 11. Motion Capture and Animation Compatibility

The long-term objective is to use the recorded data for 3D animation.

Therefore:

- Preserve all landmark coordinates.
- Preserve frame timestamps.
- Preserve person identities.
- Preserve coordinate-system metadata.
- Preserve confidence values.
- Avoid unnecessary data compression that destroys motion accuracy.
- Provide consistent frame ordering.
- Design the data model for future bone rotation calculations.

The exported data should eventually be convertible into:
- Blender animation.
- BVH motion capture files.
- Unity humanoid animation.
- Unreal Engine animation.
- NVIDIA Omniverse digital human animation.

Do not attempt to generate a fully rigged 3D animation in the first version. Focus on accurate and reliable motion recording.

## 12. Development Milestones

Build the application incrementally.

Milestone 1:
- Flutter Android application.
- Camera preview.
- MediaPipe Pose Landmarker integration.
- Single-person skeleton visualization.

Milestone 2:
- Multi-person pose detection.
- Persistent person tracking IDs.
- Skeleton overlays for multiple people.

Milestone 3:
- RECORD / STOP functionality.
- Frame timestamps.
- JSONL export.
- Landmark recording.

Milestone 4:
- Basic gesture recognition.
- Activity classification.
- Per-person activity timelines.

Milestone 5:
- Hand tracking and optional face tracking.
- Performance optimization.
- Multiple model variants.
- Recording history and export management.

Milestone 6:
- Animation-ready data structure.
- Python conversion utility for Blender/BVH.

## 13. Important Development Instructions

Before implementation:

1. Inspect the available MediaPipe Android APIs and supported model versions.
2. Verify that the chosen models support multi-person pose estimation.
3. Verify Android compatibility and local inference.
4. Verify Flutter plugin compatibility.
5. Establish the native Kotlin and Flutter communication architecture.
6. Identify any unsupported features before promising them.

Do not replace real AI inference with hardcoded sample data.

Do not create a simulated camera preview and claim that detection works.

Every feature must be tested on an actual Android device.

Build a working MVP before adding advanced features.

**Final deliverable:** A functioning Android application that can capture a live camera feed, detect multiple human poses locally, track individual people, record timestamped body movements and gestures, and export structured JSONL/JSON motion data for future 3D animation workflows.