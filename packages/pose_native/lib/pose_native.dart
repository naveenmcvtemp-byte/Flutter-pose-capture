/// Dart side of the native pose plugin: commands go down a MethodChannel,
/// per-frame results come back on an EventChannel as plain maps.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Settings sent to the native side when detection starts.
class PoseNativeSettings {
  const PoseNativeSettings({
    this.model = 'lite',
    this.maxPoses = 1,
    this.preferGpu = true,
    this.targetFps = 30,
  });

  /// 'lite' or 'full'.
  final String model;

  /// Maximum number of people MediaPipe looks for.
  final int maxPoses;

  /// Try the GPU first; the native side falls back to CPU on failure.
  final bool preferGpu;

  /// Upper limit on processed frames per second.
  final int targetFps;

  Map<String, Object> toMap() => <String, Object>{
        'model': model,
        'maxPoses': maxPoses,
        'preferGpu': preferGpu,
        'targetFps': targetFps,
      };
}

class PoseNative {
  PoseNative._();

  static const MethodChannel _control = MethodChannel('pose_native/control');
  static const EventChannel _frames = EventChannel('pose_native/frames');

  static Stream<Map<Object?, Object?>>? _events;

  /// Raw events from the native side. Each is a map with a 'type' of
  /// 'frame' or 'status'.
  static Stream<Map<Object?, Object?>> get events {
    final existing = _events;
    if (existing != null) return existing;
    final created = _frames
        .receiveBroadcastStream()
        .map((dynamic event) => event as Map<Object?, Object?>)
        .asBroadcastStream();
    _events = created;
    return created;
  }

  /// Opens the rear camera and starts pose detection (or restarts it with new settings).
  static Future<void> start(PoseNativeSettings settings) {
    return _control.invokeMethod<void>('start', settings.toMap());
  }

  /// Closes the camera and releases the model.
  static Future<void> stop() {
    return _control.invokeMethod<void>('stop');
  }
}

/// The live CameraX preview, hosted as an Android platform view.
class PoseCameraPreview extends StatelessWidget {
  const PoseCameraPreview({super.key});

  static const String viewType = 'pose_native/preview';

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return const Center(child: Text('Camera preview is only available on Android.'));
    }
    return const AndroidView(viewType: viewType);
  }
}
