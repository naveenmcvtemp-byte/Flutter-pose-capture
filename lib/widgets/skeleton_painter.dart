import 'package:flutter/material.dart';

import '../pose/landmarks.dart';
import '../pose/overlay_mapping.dart';
import '../pose/pose_frame.dart';

/// Draws bones and joints for every detected pose on top of the camera preview.
class SkeletonPainter extends CustomPainter {
  SkeletonPainter({required this.frame});

  final PoseFrame? frame;

  /// Joints below this visibility are not drawn.
  static const double minVisibility = 0.5;

  static const List<Color> poseColors = <Color>[
    Color(0xFF00E5FF),
    Color(0xFFFFD600),
    Color(0xFFFF4081),
    Color(0xFF76FF03),
    Color(0xFFFF9100),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final current = frame;
    if (current == null) return;
    final mapping = CoverMapping(
      imageWidth: current.imageWidth.toDouble(),
      imageHeight: current.imageHeight.toDouble(),
      viewWidth: size.width,
      viewHeight: size.height,
    );

    for (var p = 0; p < current.poses.length; p++) {
      final landmarks = current.poses[p].landmarks;
      if (landmarks.length < poseLandmarkCount) continue;
      final color = poseColors[p % poseColors.length];
      final bone = Paint()
        ..color = color
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      final joint = Paint()..color = Colors.white;
      final jointRing = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;

      Offset toView(PoseLandmark lm) {
        final (x, y) = mapping.map(lm.x, lm.y);
        return Offset(x, y);
      }

      for (final (a, b) in poseConnections) {
        final la = landmarks[a];
        final lb = landmarks[b];
        if (!_visible(la) || !_visible(lb)) continue;
        canvas.drawLine(toView(la), toView(lb), bone);
      }
      for (final lm in landmarks) {
        if (!_visible(lm)) continue;
        final c = toView(lm);
        canvas.drawCircle(c, 4, joint);
        canvas.drawCircle(c, 4, jointRing);
      }
    }
  }

  bool _visible(PoseLandmark lm) {
    final v = lm.visibility;
    return v == null || v >= minVisibility;
  }

  @override
  bool shouldRepaint(SkeletonPainter oldDelegate) => oldDelegate.frame != frame;
}
