import 'dart:async';

import 'package:flutter/material.dart';

/// Data satu hadits shahih/hasan seputar keutamaan sholat.
class HadithItem {
  const HadithItem({
    required this.category,
    required this.title,
    required this.arabicText,
    required this.translation,
    required this.source,
    required this.icon,
  });

  final String category;
  final String title;
  final String arabicText;
  final String translation;
  final String source;
  final IconData icon;
}

/// Carousel hadits-hadits keutamaan sholat, berjamaah, awal waktu, dan sunnah sebelum sholat wajib.
class HadithCarousel extends StatefulWidget {
  const HadithCarousel({super.key});

  static const List<HadithItem> items = [
    HadithItem(
      category: 'Keutamaan Sholat',
      title: 'Sholat sebagai Penyejuk & Ketenangan Jiwa',
      arabicText: 'يَا بِلَالُ أَقِمِ الصَّلَاةَ، أَرِحْنَا بِهَا',
      translation:
          '"Wahai Bilal, kumandangkanlah iqamah sholat, istirahatkan dan tenangkan kami dengannya."',
      source: 'HR. Abu Dawud no. 4985 & Ahmad',
      icon: Icons.favorite_rounded,
    ),
    HadithItem(
      category: 'Keutamaan Sholat',
      title: 'Penghapus Dosa Bagaikan Sungai Jernih',
      arabicText:
          'أَرَأَيْتُمْ لَوْ أَنَّ نَهْرًا بِبَابِ أَحَدِكُمْ يَغْتَسِلُ مِنْهُ كُلَّ يَوْمٍ خَمْسَ مَرَّاتٍ، هَلْ يَبْقَى مِنْ دَرَنِهِ شَيْءٌ؟',
      translation:
          '"Bagaimana pendapat kalian jika ada sungai di depan pintu rumah salah seorang dari kalian yang ia mandi darinya lima kali sehari, apakah masih tersisa kotorannya?" Begitulah perumpamaan sholat lima waktu.',
      source: 'HR. Bukhari no. 528 & Muslim no. 667',
      icon: Icons.water_drop_rounded,
    ),
    HadithItem(
      category: 'Sholat Berjamaah',
      title: 'Keutamaan 27 Derajat Sholat Berjamaah',
      arabicText:
          'صَلَاةُ الْجَمَاعَةِ تَفْضُلُ صَلَاةَ الْفَذِّ بِسَبْعٍ وَعِشْرِينَ دَرَجَةً',
      translation:
          '"Sholat berjamaah lebih utama daripada sholat sendirian sebanyak dua puluh tujuh derajat."',
      source: 'HR. Bukhari no. 645 & Muslim no. 650',
      icon: Icons.groups_rounded,
    ),
    HadithItem(
      category: 'Sholat di Awal Waktu',
      title: 'Amalan yang Paling Dicintai Allah',
      arabicText: 'أَيُّ الْعَمَلِ أَحَبُّ إِلَى اللَّهِ؟ قَالَ: الصَّلَاةُ عَلَى وَقْتِهَا',
      translation:
          'Ditanyakan kepada Nabi ﷺ: "Amalan apakah yang paling dicintai Allah?" Beliau menjawab: "Sholat tepat pada waktunya."',
      source: 'HR. Bukhari no. 527 & Muslim no. 85',
      icon: Icons.alarm_on_rounded,
    ),
    HadithItem(
      category: 'Sunnah Sebelum Sholat Wajib',
      title: 'Sholat Sunnah Rawatib & Qabliyah Subuh',
      arabicText:
          'رَكْعَتَا الْفَجْرِ خَيْرٌ مِنَ الدُّنْيَا وَمَا فِيهَا',
      translation:
          '"Dua rakaat sholat sunnah fajar (qabliyah Subuh) lebih baik daripada dunia beserta seluruh isinya."',
      source: 'HR. Muslim no. 725',
      icon: Icons.wb_twilight_rounded,
    ),
    HadithItem(
      category: 'Sunnah Sebelum Sholat Wajib',
      title: 'Wudhu Sempurna, Menjawab Adzan & Doa Pra-Iqamah',
      arabicText:
          'الدُّعَاءُ لَا يُرَدُّ بَيْنَ الْأَذَانِ وَالْإِقَامَةِ',
      translation:
          '"Doa yang dipanjatkan di antara adzan dan iqamah tidak akan ditolak." Sempurnakan wudhu, bersiwak, dan jawablah seruan adzan sebelum menunaikan sholat wajib.',
      source: 'HR. Abu Dawud no. 521 & Tirmidzi no. 212',
      icon: Icons.auto_awesome_rounded,
    ),
  ];

  @override
  State<HadithCarousel> createState() => _HadithCarouselState();
}

class _HadithCarouselState extends State<HadithCarousel> {
  final PageController _controller = PageController();
  int _currentIndex = 0;
  Timer? _autoSlideTimer;

  @override
  void initState() {
    super.initState();
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_currentIndex + 1) % HadithCarousel.items.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: isDark
                ? const Color(0xFF064E3B).withValues(alpha: 0.55)
                : const Color(0xFF047857).withValues(alpha: 0.08),
            child: Row(
              children: [
                const Icon(
                  Icons.menu_book_rounded,
                  size: 18,
                  color: Color(0xFFD97706),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mutiara Hadits Keutamaan Sholat',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Hadits Sebelumnya',
                  onPressed: () {
                    final prev = (_currentIndex - 1 + HadithCarousel.items.length) %
                        HadithCarousel.items.length;
                    _controller.animateToPage(
                      prev,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    );
                  },
                  icon: const Icon(Icons.chevron_left_rounded, size: 20),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Hadits Berikutnya',
                  onPressed: () {
                    final next =
                        (_currentIndex + 1) % HadithCarousel.items.length;
                    _controller.animateToPage(
                      next,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    );
                  },
                  icon: const Icon(Icons.chevron_right_rounded, size: 20),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 220,
            child: PageView.builder(
              controller: _controller,
              itemCount: HadithCarousel.items.length,
              onPageChanged: (idx) => setState(() => _currentIndex = idx),
              itemBuilder: (context, index) {
                final item = HadithCarousel.items[index];
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD97706)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  item.icon,
                                  size: 14,
                                  color: const Color(0xFFD97706),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  item.category,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFD97706),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${index + 1}/${HadithCarousel.items.length}',
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.arabicText,
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: 'AmiriNaskh',
                          fontSize: 20,
                          height: 1.75,
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.translation,
                        style: theme.textTheme.bodySmall?.copyWith(
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.source,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontStyle: FontStyle.italic,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(HadithCarousel.items.length, (i) {
                final active = i == _currentIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: active
                        ? const Color(0xFF047857)
                        : theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
