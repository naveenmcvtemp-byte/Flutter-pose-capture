import 'package:flutter_test/flutter_test.dart';
import 'package:pose_capture/pose/landmarks.dart';

void main() {
  test('there are 33 uniquely named landmarks in MediaPipe order', () {
    expect(poseLandmarkNames.length, poseLandmarkCount);
    expect(poseLandmarkNames.toSet().length, poseLandmarkCount);
    expect(poseLandmarkNames[0], 'nose');
    expect(poseLandmarkNames[11], 'left_shoulder');
    expect(poseLandmarkNames[12], 'right_shoulder');
    expect(poseLandmarkNames[23], 'left_hip');
    expect(poseLandmarkNames[32], 'right_foot_index');
  });

  test('every bone joins two different, valid landmarks', () {
    expect(poseConnections.length, 35);
    for (final (a, b) in poseConnections) {
      expect(a, inInclusiveRange(0, poseLandmarkCount - 1));
      expect(b, inInclusiveRange(0, poseLandmarkCount - 1));
      expect(a, isNot(b));
    }
  });
}
