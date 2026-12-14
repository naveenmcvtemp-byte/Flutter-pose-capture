import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pose_capture/pose/pose_frame.dart';

void main() {
  test('unpackLandmarks reads 5 values per landmark and maps -1 to null', () {
    final values = <double>[
      0.1, 0.2, -0.3, 0.9, 0.8, //
      0.5, 0.6, 0.0, -1, -1,
    ];
    final landmarks = unpackLandmarks(values);
    expect(landmarks.length, 2);
    expect(landmarks[0].x, 0.1);
    expect(landmarks[0].y, 0.2);
    expect(landmarks[0].z, -0.3);
    expect(landmarks[0].visibility, 0.9);
    expect(landmarks[0].presence, 0.8);
    expect(landmarks[1].x, 0.5);
    expect(landmarks[1].visibility, isNull);
    expect(landmarks[1].presence, isNull);
  });

  test('unpackLandmarks ignores an incomplete trailing landmark', () {
    expect(unpackLandmarks(<double>[1, 2, 3, 4, 5, 6, 7]).length, 1);
    expect(unpackLandmarks(<double>[]), isEmpty);
  });

  test('PoseFrame.fromMap decodes a native frame map', () {
    final image = Float32List.fromList(List<double>.filled(33 * 5, 0.5));
    final world = Float32List.fromList(List<double>.filled(33 * 5, 0.25));
    final map = <Object?, Object?>{
      'type': 'frame',
      'frameNumber': 7,
      'timestampMs': 233,
      'wallClockMs': 1765708201066,
      'imageWidth': 480,
      'imageHeight': 640,
      'inferenceMs': 18.5,
      'fps': 29.7,
      'model': 'lite',
      'delegate': 'GPU',
      'poses': <Object?>[image],
      'worldPoses': <Object?>[world],
    };
    final frame = PoseFrame.fromMap(map);
    expect(frame.frameNumber, 7);
    expect(frame.timestampMs, 233);
    expect(frame.wallClockMs, 1765708201066);
    expect(frame.imageWidth, 480);
    expect(frame.imageHeight, 640);
    expect(frame.inferenceMs, 18.5);
    expect(frame.fps, 29.7);
    expect(frame.model, 'lite');
    expect(frame.delegate, 'GPU');
    expect(frame.poses.length, 1);
    expect(frame.poses[0].landmarks.length, 33);
    expect(frame.poses[0].worldLandmarks.length, 33);
    expect(frame.poses[0].landmarks[0].x, 0.5);
    expect(frame.poses[0].worldLandmarks[32].z, 0.25);
  });

  test('PoseFrame.fromMap handles a frame with nobody in it', () {
    final frame = PoseFrame.fromMap(<Object?, Object?>{
      'frameNumber': 1,
      'timestampMs': 0,
      'poses': <Object?>[],
      'worldPoses': <Object?>[],
    });
    expect(frame.poses, isEmpty);
    expect(frame.model, '');
    expect(frame.fps, 0.0);
  });

  test('PoseFrame.fromMap accepts plain number lists', () {
    final frame = PoseFrame.fromMap(<Object?, Object?>{
      'poses': <Object?>[
        <Object?>[1, 2, 3, 1, 1],
      ],
    });
    expect(frame.poses.length, 1);
    expect(frame.poses[0].landmarks[0].x, 1.0);
    expect(frame.poses[0].worldLandmarks, isEmpty);
  });
}
