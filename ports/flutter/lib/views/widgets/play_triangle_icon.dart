import 'package:flutter/material.dart';

/// Optically balanced, non-skewed vector play triangle icon.
///
/// Replaces Unicode `'▶'` glyphs inside italic/heavy display buttons so the
/// play mark never suffers from faux-oblique shear, baseline drop, or OS
/// symbol-font fallback inconsistency.
class PlayTriangleIcon extends StatelessWidget {
  final double size;
  final Color color;

  const PlayTriangleIcon({
    super.key,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PlayTrianglePainter(color: color),
      ),
    );
  }
}

class _PlayTrianglePainter extends CustomPainter {
  final Color color;

  const _PlayTrianglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final strokeRadius = (w * 0.11).clamp(1.0, 2.2);

    // Shifted +8% right of geometric center so optical centroid aligns cleanly.
    final leftX = w * 0.20;
    final rightX = w * 0.90;
    final topY = h * 0.13;
    final bottomY = h * 0.87;
    final midY = h * 0.50;

    final path = Path()
      ..moveTo(leftX, topY)
      ..lineTo(rightX, midY)
      ..lineTo(leftX, bottomY)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeRadius
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _PlayTrianglePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Crisp vector stop square icon for active game sessions (`STOP GAME`).
class StopSquareIcon extends StatelessWidget {
  final double size;
  final Color color;

  const StopSquareIcon({
    super.key,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final inset = size * 0.16;
    return SizedBox(
      width: size,
      height: size,
      child: Padding(
        padding: EdgeInsets.all(inset),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular((size * 0.10).clamp(1.0, 2.5)),
          ),
        ),
      ),
    );
  }
}

