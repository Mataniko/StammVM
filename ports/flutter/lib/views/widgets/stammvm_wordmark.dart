import 'package:flutter/material.dart';

/// Signature StammVM brand wordmark and geometric Big-Box cartridge/diskette badge.
class StammVMWordmark extends StatelessWidget {
  final double fontSize;
  final bool showBadge;

  const StammVMWordmark({
    super.key,
    this.fontSize = 20,
    this.showBadge = true,
  });

  @override
  Widget build(BuildContext context) {
    final badgeSize = (fontSize * 1.12).roundToDouble();
    return Semantics(
      label: 'StammVM',
      header: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showBadge) ...[
            SizedBox(
              width: badgeSize,
              height: badgeSize,
              child: const CustomPaint(
                painter: _StammVMBadgePainter(),
              ),
            ),
            SizedBox(width: (fontSize * 0.38).roundToDouble()),
          ],
          Flexible(
            child: Text.rich(
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Stamm',
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                      color: const Color(0xFF1ED760),
                      letterSpacing: -0.5,
                      height: 1.0,
                    ),
                  ),
                  TextSpan(
                    text: 'VM',
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFFF8FAFC),
                      letterSpacing: -0.4,
                      height: 1.0,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StammVMBadgePainter extends CustomPainter {
  const _StammVMBadgePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final notch = w * 0.24;

    // Notched 3.5" diskette / cartridge outer silhouette
    final outer = Path()
      ..moveTo(w * 0.08, h * 0.08)
      ..lineTo(w - notch, h * 0.08)
      ..lineTo(w * 0.92, notch)
      ..lineTo(w * 0.92, h * 0.92)
      ..lineTo(w * 0.08, h * 0.92)
      ..close();

    final fillPaint = Paint()
      ..color = const Color(0xFF1ED760)
      ..style = PaintingStyle.fill;
    canvas.drawPath(outer, fillPaint);

    // Top shutter block (#121212)
    final shutterRect = Rect.fromLTWH(w * 0.24, h * 0.08, w * 0.40, h * 0.30);
    canvas.drawRect(
      shutterRect,
      Paint()..color = const Color(0xFF121212),
    );
    // Metal slider window (#F8FAFC)
    canvas.drawRect(
      Rect.fromLTWH(w * 0.46, h * 0.14, w * 0.11, h * 0.18),
      Paint()..color = const Color(0xFFF8FAFC),
    );

    // Bottom label sticker (#FF6B00 warm Big-Box stripe + #FFFFFDF7 label)
    final labelRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.20, h * 0.52, w * 0.60, h * 0.32),
      Radius.circular(w * 0.05),
    );
    canvas.drawRRect(
      labelRect,
      Paint()..color = const Color(0xFFFFFDF7),
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.20, h * 0.52, w * 0.60, h * 0.11),
      Paint()..color = const Color(0xFFFF6B00),
    );

    // Crisp outer ink stroke
    final borderPaint = Paint()
      ..color = const Color(0xFF0A0A0A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.075).clamp(1.2, 2.0)
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(outer, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _StammVMBadgePainter oldDelegate) => false;
}

