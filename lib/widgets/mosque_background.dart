import 'dart:async';

import 'package:flutter/material.dart';

class MosqueBackground extends StatefulWidget {
  const MosqueBackground({super.key});

  static const List<String> _images = [
    'assets/images/istiqlal.jpg',
    'assets/images/baiturrahman.jpg',
    'assets/images/masjid_agung_jawa_tengah.jpg',
    'assets/images/masjid_agung_al_faruq_sangatta.jpg',
  ];

  @override
  State<MosqueBackground> createState() => _MosqueBackgroundState();
}

class _MosqueBackgroundState extends State<MosqueBackground> {
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (!mounted) return;
      setState(() {
        _index = (_index + 1) % MosqueBackground._images.length;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Positioned.fill(
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 900),
            child: Image.asset(
              MosqueBackground._images[_index],
              key: ValueKey<int>(_index),
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
            ),
          ),
          ColoredBox(
            color: isDark ? const Color(0xCC05130E) : const Color(0xB8F8FAFC),
          ),
        ],
      ),
    );
  }
}
