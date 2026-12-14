import 'package:flutter_test/flutter_test.dart';
import 'package:pose_capture/pose/overlay_mapping.dart';

void main() {
  test('same aspect ratio: plain scaling, no offset', () {
    final m = CoverMapping(imageWidth: 480, imageHeight: 640, viewWidth: 300, viewHeight: 400);
    expect(m.scale, 0.625);
    expect(m.map(0, 0), (0.0, 0.0));
    expect(m.map(0.5, 0.5), (150.0, 200.0));
    expect(m.map(1, 1), (300.0, 400.0));
  });

  test('taller view: image is scaled up and cropped left and right', () {
    final m = CoverMapping(imageWidth: 480, imageHeight: 640, viewWidth: 300, viewHeight: 500);
    // scale = max(300/480, 500/640) = max(0.625, 0.78125)
    expect(m.scale, 0.78125);
    // scaled image is 375 x 500, centred: (300 - 375) / 2 = -37.5
    expect(m.offsetX, -37.5);
    expect(m.offsetY, 0.0);
    expect(m.map(0, 0), (-37.5, 0.0));
    expect(m.map(1, 1), (337.5, 500.0));
    expect(m.map(0.5, 0.5), (150.0, 250.0));
  });

  test('wider view: image is cropped top and bottom', () {
    final m = CoverMapping(imageWidth: 480, imageHeight: 640, viewWidth: 600, viewHeight: 400);
    // scale = max(1.25, 0.625) = 1.25 -> 600 x 800, offsetY = (400 - 800) / 2 = -200
    expect(m.scale, 1.25);
    expect(m.offsetY, -200.0);
    expect(m.map(0.5, 0.5), (300.0, 200.0));
  });

  test('unknown image size falls back to the view size', () {
    final m = CoverMapping(imageWidth: 0, imageHeight: 0, viewWidth: 300, viewHeight: 400);
    expect(m.map(0.5, 0.5), (150.0, 200.0));
  });
}
