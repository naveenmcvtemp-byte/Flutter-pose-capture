/// Maps normalized image coordinates onto the preview widget.
///
/// The native PreviewView uses FILL_CENTER: the camera image is scaled to cover the
/// whole view and centred, cropping whatever spills over. This class does the same
/// maths so the skeleton lands on the person.
class CoverMapping {
  CoverMapping._(this.scale, this.offsetX, this.offsetY, this.imageWidth, this.imageHeight);

  factory CoverMapping({
    required double imageWidth,
    required double imageHeight,
    required double viewWidth,
    required double viewHeight,
  }) {
    if (imageWidth <= 0 || imageHeight <= 0) {
      return CoverMapping._(1, 0, 0, viewWidth, viewHeight);
    }
    final scaleX = viewWidth / imageWidth;
    final scaleY = viewHeight / imageHeight;
    final scale = scaleX > scaleY ? scaleX : scaleY;
    final offsetX = (viewWidth - imageWidth * scale) / 2;
    final offsetY = (viewHeight - imageHeight * scale) / 2;
    return CoverMapping._(scale, offsetX, offsetY, imageWidth, imageHeight);
  }

  final double scale;
  final double offsetX;
  final double offsetY;
  final double imageWidth;
  final double imageHeight;

  /// (nx, ny) in 0..1 of the image -> (x, y) in view pixels.
  (double, double) map(double nx, double ny) {
    return (
      nx * imageWidth * scale + offsetX,
      ny * imageHeight * scale + offsetY,
    );
  }
}
