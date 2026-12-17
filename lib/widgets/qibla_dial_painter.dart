import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Kalkulator arah kiblat menggunakan rumus bearing trigonometri bola.
class QiblaMath {
  static const double kaabaLat = 21.422487;
  static const double kaabaLon = 39.826206;

  /// Menghitung sudut bearing kiblat dalam derajat (0° - 360°, searah jarum jam dari Utara).
  static double calculateBearing({
    required double latitude,
    required double longitude,
  }) {
    final phi1 = _degToRad(latitude);
    final phi2 = _degToRad(kaabaLat);
    final deltaLambda = _degToRad(kaabaLon - longitude);

    final y = math.sin(deltaLambda) * math.cos(phi2);
    final x = math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(deltaLambda);

    final theta = math.atan2(y, x);
    return (_radToDeg(theta) + 360.0) % 360.0;
  }

  /// Menghitung jarak garis lurus (Haversine) ke Ka'bah dalam kilometer.
  static double distanceToKaabaKm({
    required double latitude,
    required double longitude,
  }) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(kaabaLat - latitude);
    final dLon = _degToRad(kaabaLon - longitude);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(_degToRad(latitude)) *
            math.cos(_degToRad(kaabaLat)) *
            math.pow(math.sin(dLon / 2), 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  /// Menghitung selisih sudut terpendek (-180° s/d +180°) antara heading perangkat dan kiblat.
  static double signedAngleDiff(double targetDeg, double headingDeg) {
    return ((targetDeg - headingDeg + 540.0) % 360.0) - 180.0;
  }

  static String compassCardinal(double deg) {
    const dirs = ['U', 'TL', 'T', 'TG', 'S', 'BD', 'B', 'BL'];
    final index = ((deg + 22.5) % 360) ~/ 45;
    return dirs[index];
  }

  static double _degToRad(double deg) => deg * math.pi / 180.0;
  static double _radToDeg(double rad) => rad * 180.0 / math.pi;
}

/// Dial kompas kiblat modern dengan penanda mata angin dan panah Ka'bah emas.
class QiblaDialPainter extends CustomPainter {
  const QiblaDialPainter({
    required this.headingDeg,
    required this.qiblaBearingDeg,
    required this.isAligned,
    required this.primaryColor,
    required this.accentColor,
    required this.surfaceColor,
    required this.onSurfaceColor,
  });

  final double headingDeg;
  final double qiblaBearingDeg;
  final bool isAligned;
  final Color primaryColor;
  final Color accentColor;
  final Color surfaceColor;
  final Color onSurfaceColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 12;

    // Lingkaran luar dengan sorotan emas saat sejajar kiblat.
    final outerRing = Paint()
      ..color = isAligned ? accentColor : primaryColor.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = isAligned ? 5 : 2.5;
    canvas.drawCircle(center, radius, outerRing);

    final bgPaint = Paint()
      ..color = surfaceColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius - 3, bgPaint);

    // Rotasikan dial berlawanan arah heading agar Utara sejajar utara bumi.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-headingDeg * math.pi / 180.0);

    // Garis skala derajat setiap 15 derajat.
    for (var deg = 0; deg < 360; deg += 15) {
      final rad = (deg - 90) * math.pi / 180.0;
      final isMajor = deg % 90 == 0;
      final isMedium = deg % 45 == 0;
      final innerR = radius - (isMajor ? 20 : (isMedium ? 14 : 9));
      final outerR = radius - 5;

      final tickPaint = Paint()
        ..color = deg == 0
            ? const Color(0xFFDC2626)
            : onSurfaceColor.withValues(alpha: isMajor ? 0.75 : 0.3)
        ..strokeWidth = isMajor ? 2.5 : 1.2;

      canvas.drawLine(
        Offset(innerR * math.cos(rad), innerR * math.sin(rad)),
        Offset(outerR * math.cos(rad), outerR * math.sin(rad)),
        tickPaint,
      );
    }

    // Label arah mata angin (U, T, S, B).
    const cardinals = {0: 'U', 90: 'T', 180: 'S', 270: 'B'};
    cardinals.forEach((deg, label) {
      final rad = (deg - 90) * math.pi / 180.0;
      final textRadius = radius - 34;
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: deg == 0 ? const Color(0xFFDC2626) : onSurfaceColor,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final pos = Offset(
        textRadius * math.cos(rad) - tp.width / 2,
        textRadius * math.sin(rad) - tp.height / 2,
      );
      tp.paint(canvas, pos);
    });

    // Jarum penunjuk kiblat pada sudut bearing Ka'bah.
    canvas.save();
    canvas.rotate(qiblaBearingDeg * math.pi / 180.0);

    final arrowPaint = Paint()
      ..color = isAligned ? accentColor : primaryColor
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(0, -(radius - 46))
      ..lineTo(-11, -18)
      ..lineTo(0, -26)
      ..lineTo(11, -18)
      ..close();
    canvas.drawPath(path, arrowPaint);

    // Garis poros menuju Ka'bah.
    final shaftPaint = Paint()
      ..color = (isAligned ? accentColor : primaryColor).withValues(alpha: 0.75)
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset.zero, Offset(0, -(radius - 56)), shaftPaint);

    // Ikon Ka'bah kecil di ujung penunjuk.
    final kaabaRect = Rect.fromCenter(
      center: Offset(0, -(radius - 30)),
      width: 18,
      height: 18,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(kaabaRect, const Radius.circular(3)),
      Paint()..color = const Color(0xFF111827),
    );
    canvas.drawLine(
      Offset(-7, -(radius - 26)),
      Offset(7, -(radius - 26)),
      Paint()
        ..color = accentColor
        ..strokeWidth = 2,
    );

    canvas.restore();
    canvas.restore();

    // Titik poros tengah.
    canvas.drawCircle(
      center,
      8,
      Paint()..color = isAligned ? accentColor : primaryColor,
    );
    canvas.drawCircle(
      center,
      3.5,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant QiblaDialPainter oldDelegate) =>
      oldDelegate.headingDeg != headingDeg ||
      oldDelegate.qiblaBearingDeg != qiblaBearingDeg ||
      oldDelegate.isAligned != isAligned ||
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.surfaceColor != surfaceColor;
}
