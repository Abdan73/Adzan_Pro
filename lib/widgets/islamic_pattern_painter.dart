import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Melukis ornamen geometris Islami (bintang segi delapan) secara halus sebagai latar kartu.
class IslamicPatternPainter extends CustomPainter {
  const IslamicPatternPainter({
    this.color = const Color(0x18FFFFFF),
    this.cellSize = 54,
  });

  final Color color;
  final double cellSize;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final cols = (size.width / cellSize).ceil() + 1;
    final rows = (size.height / cellSize).ceil() + 1;
    final radius = cellSize * 0.34;

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final cx = c * cellSize + (r.isOdd ? cellSize * 0.5 : 0);
        final cy = r * cellSize;
        _drawRubElHizb(canvas, Offset(cx, cy), radius, paint);
      }
    }
  }

  void _drawRubElHizb(Canvas canvas, Offset center, double radius, Paint paint) {
    _drawRotatedSquare(canvas, center, radius, 0, paint);
    _drawRotatedSquare(canvas, center, radius, math.pi / 4, paint);
  }

  void _drawRotatedSquare(
    Canvas canvas,
    Offset center,
    double radius,
    double angleOffset,
    Paint paint,
  ) {
    final path = Path();
    for (var i = 0; i < 4; i++) {
      final angle = angleOffset + (math.pi / 2) * i;
      final point = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant IslamicPatternPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.cellSize != cellSize;
}
