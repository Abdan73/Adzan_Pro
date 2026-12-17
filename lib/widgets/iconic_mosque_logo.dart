import 'package:flutter/material.dart';

/// Logo masjid ikonik dengan kubah utama, bulan sabit emas, dua menara, dan gerbang lengkung.
class IconicMosqueLogo extends StatelessWidget {
  const IconicMosqueLogo({
    super.key,
    this.size = 40,
    this.showBadgeBackground = true,
  });

  final double size;
  final bool showBadgeBackground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: showBadgeBackground
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.28),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF064E3B), Color(0xFF047857)],
              ),
              border: Border.all(
                color: const Color(0xFFFBBF24).withValues(alpha: 0.7),
                width: 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF064E3B).withValues(alpha: 0.25),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            )
          : null,
      padding: EdgeInsets.all(size * 0.14),
      child: CustomPaint(
        painter: _MosqueSilhouettePainter(),
      ),
    );
  }
}

class _MosqueSilhouettePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final goldPaint = Paint()
      ..color = const Color(0xFFFBBF24)
      ..style = PaintingStyle.fill;

    final whitePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final shadowArchPaint = Paint()
      ..color = const Color(0xFF064E3B)
      ..style = PaintingStyle.fill;

    // Bulan sabit emas di puncak kubah utama.
    final crescentCenter = Offset(w * 0.5, h * 0.11);
    final crescentR = w * 0.085;
    final crescentPath = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: crescentCenter, radius: crescentR)),
      Path()
        ..addOval(
          Rect.fromCircle(
            center: Offset(crescentCenter.dx + crescentR * 0.35, crescentCenter.dy - crescentR * 0.12),
            radius: crescentR * 0.8,
          ),
        ),
    );
    canvas.drawPath(crescentPath, goldPaint);

    // Tiang puncak kubah.
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.21),
        width: w * 0.035,
        height: h * 0.08,
      ),
      goldPaint,
    );

    // Kubah utama.
    final domePath = Path()
      ..moveTo(w * 0.27, h * 0.50)
      ..quadraticBezierTo(w * 0.28, h * 0.26, w * 0.50, h * 0.23)
      ..quadraticBezierTo(w * 0.72, h * 0.26, w * 0.73, h * 0.50)
      ..close();
    canvas.drawPath(domePath, whitePaint);

    // Sabuk emas di dasar kubah.
    canvas.drawRect(
      Rect.fromLTWH(w * 0.25, h * 0.49, w * 0.50, h * 0.045),
      goldPaint,
    );

    // Menara kiri & kanan.
    for (final xCenter in [w * 0.14, w * 0.86]) {
      final minaretW = w * 0.11;
      // Badan menara.
      canvas.drawRect(
        Rect.fromLTWH(
          xCenter - minaretW / 2,
          h * 0.34,
          minaretW,
          h * 0.56,
        ),
        whitePaint,
      );
      // Kubah kecil menara.
      final capPath = Path()
        ..moveTo(xCenter - minaretW * 0.6, h * 0.34)
        ..quadraticBezierTo(xCenter, h * 0.21, xCenter + minaretW * 0.6, h * 0.34)
        ..close();
      canvas.drawPath(capPath, goldPaint);
      // Balkon menara.
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(xCenter, h * 0.44),
          width: minaretW * 1.35,
          height: h * 0.035,
        ),
        goldPaint,
      );
    }

    // Dinding utama masjid.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.21, h * 0.535, w * 0.58, h * 0.365),
        Radius.circular(w * 0.03),
      ),
      whitePaint,
    );

    // Pintu gerbang lengkung masjid.
    final archPath = Path()
      ..moveTo(w * 0.41, h * 0.90)
      ..lineTo(w * 0.41, h * 0.70)
      ..quadraticBezierTo(w * 0.50, h * 0.59, w * 0.59, h * 0.70)
      ..lineTo(w * 0.59, h * 0.90)
      ..close();
    canvas.drawPath(archPath, shadowArchPaint);

    // Jendela lengkung kecil kiri & kanan.
    for (final wx in [w * 0.30, w * 0.70]) {
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromCenter(
            center: Offset(wx, h * 0.72),
            width: w * 0.075,
            height: h * 0.14,
          ),
          topLeft: Radius.circular(w * 0.04),
          topRight: Radius.circular(w * 0.04),
        ),
        shadowArchPaint,
      );
    }

    // Lantai dasar emas.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.06, h * 0.89, w * 0.88, h * 0.06),
        Radius.circular(w * 0.03),
      ),
      goldPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
