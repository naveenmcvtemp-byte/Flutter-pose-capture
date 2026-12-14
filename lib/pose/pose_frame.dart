/// Decodes the per-frame maps sent by the native plugin. Pure Dart, no widgets.
library;

/// Numbers per landmark in the packed native lists: x, y, z, visibility, presence.
const int valuesPerLandmark = 5;

class PoseLandmark {
  const PoseLandmark({
    required this.x,
    required this.y,
    required this.z,
    this.visibility,
    this.presence,
  });

  /// For image landmarks: x and y are 0..1 across the upright camera image,
  /// z is depth relative to the hips (same scale as x, smaller = closer).
  /// For world landmarks: metres, origin at the centre of the hips (estimated, not measured).
  final double x;
  final double y;
  final double z;

  /// 0..1, or null when the model did not provide it.
  final double? visibility;
  final double? presence;
}

class DetectedPose {
  const DetectedPose({required this.landmarks, required this.worldLandmarks});

  final List<PoseLandmark> landmarks;
  final List<PoseLandmark> worldLandmarks;
}

class PoseFrame {
  const PoseFrame({
    required this.frameNumber,
    required this.timestampMs,
    required this.wallClockMs,
    required this.imageWidth,
    required this.imageHeight,
    required this.inferenceMs,
    required this.fps,
    required this.model,
    required this.delegate,
    required this.poses,
  });

  /// 1, 2, 3... counts only frames that were actually processed.
  final int frameNumber;

  /// Milliseconds since the first processed frame (camera sensor clock, monotonic).
  final int timestampMs;

  /// Phone wall clock (ms since epoch) when the frame was processed.
  final int wallClockMs;

  final int imageWidth;
  final int imageHeight;
  final double inferenceMs;
  final double fps;
  final String model;
  final String delegate;
  final List<DetectedPose> poses;

  static PoseFrame fromMap(Map<Object?, Object?> map) {
    final rawPoses = (map['poses'] as List<Object?>?) ?? const <Object?>[];
    final rawWorld = (map['worldPoses'] as List<Object?>?) ?? const <Object?>[];
    final poses = <DetectedPose>[];
    for (var i = 0; i < rawPoses.length; i++) {
      final image = unpackLandmarks(_doubles(rawPoses[i]));
      final world = i < rawWorld.length
          ? unpackLandmarks(_doubles(rawWorld[i]))
          : const <PoseLandmark>[];
      poses.add(DetectedPose(landmarks: image, worldLandmarks: world));
    }
    return PoseFrame(
      frameNumber: _int(map['frameNumber']),
      timestampMs: _int(map['timestampMs']),
      wallClockMs: _int(map['wallClockMs']),
      imageWidth: _int(map['imageWidth']),
      imageHeight: _int(map['imageHeight']),
      inferenceMs: _double(map['inferenceMs']),
      fps: _double(map['fps']),
      model: (map['model'] as String?) ?? '',
      delegate: (map['delegate'] as String?) ?? '',
      poses: poses,
    );
  }
}

/// Turns [x, y, z, visibility, presence, x, y, ...] into landmarks.
/// A negative visibility or presence means "not provided" and becomes null.
List<PoseLandmark> unpackLandmarks(List<double> values) {
  final count = values.length ~/ valuesPerLandmark;
  final out = <PoseLandmark>[];
  for (var i = 0; i < count; i++) {
    final o = i * valuesPerLandmark;
    final visibility = values[o + 3];
    final presence = values[o + 4];
    out.add(PoseLandmark(
      x: values[o],
      y: values[o + 1],
      z: values[o + 2],
      visibility: visibility < 0 ? null : visibility,
      presence: presence < 0 ? null : presence,
    ));
  }
  return out;
}

List<double> _doubles(Object? value) {
  if (value is List<double>) return value; // Float32List / Float64List
  if (value is List) {
    return <double>[for (final v in value) (v as num).toDouble()];
  }
  return const <double>[];
}

int _int(Object? value) => value is num ? value.toInt() : 0;

double _double(Object? value) => value is num ? value.toDouble() : 0.0;
