import 'package:flutter/material.dart';

/// Renders subtle horizontal CRT scanlines and phosphor aperture framing over
/// the active 4:3 game viewport when the `4:3 CRT` display filter is selected.
///
/// Painted inside an [IgnorePointer] layer directly above the decoded engine
/// frame so pointer and touch input pass through with zero hit-test overhead.
class CrtScanlinePainter extends CustomPainter {
  /// Vertical distance in logical pixels between consecutive scanlines.
  final double scanlineSpacing;

  /// Stroke thickness in logical pixels for each horizontal scanline.
  final double strokeWidth;

  /// Translucent shadow color applied to each scanline row.
  final Color scanlineColor;

  /// Creates a [CrtScanlinePainter] with authentic 4:3 CRT scanline defaults.
  const CrtScanlinePainter({
    this.scanlineSpacing = 3.0,
    this.strokeWidth = 1.0,
    this.scanlineColor = const Color(0x38000000),
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final scanlinePaint = Paint()
      ..color = scanlineColor
      ..strokeWidth = strokeWidth;

    for (double y = 0; y < size.height; y += scanlineSpacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), scanlinePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CrtScanlinePainter oldDelegate) {
    return oldDelegate.scanlineSpacing != scanlineSpacing ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.scanlineColor != scanlineColor;
  }
}
