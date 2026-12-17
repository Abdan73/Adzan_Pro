import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/quran_model.dart';
import '../services/notifikasi_adzan_service.dart';
import '../services/quran_service.dart';

enum QuranViewMode { surahList, mushafBook }

/// Tab 3: Al-Qur'an Digital dengan Khat Naskh (`AmiriNaskh`),
/// Mode Daftar 114 Surah, dan Mode Buku / Mushaf 604 Halaman.
class QuranTab extends StatefulWidget {
  const QuranTab({super.key});

  @override
  State<QuranTab> createState() => _QuranTabState();
}

class _QuranTabState extends State<QuranTab> {
  static const String _prefLastReadKey = 'quran_last_read_v1';
  static const String _prefMushafPageKey = 'quran_last_mushaf_page_v1';

  final QuranService _quranService = QuranService();
  final TextEditingController _searchController = TextEditingController();

  QuranViewMode _viewMode = QuranViewMode.surahList;
  int _activeMushafPage = 1;

  List<SurahSummary> _allSurahs = [];
  List<SurahSummary> _filteredSurahs = [];
  LastReadQuran? _lastRead;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    await _loadLastRead();

    try {
      final list = await _quranService.getDaftarSurah();
      if (!mounted) return;
      setState(() {
        _allSurahs = list;
        _filteredSurahs = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _loadLastRead() async {
    final prefs = await SharedPreferences.getInstance();
    final savedPage = prefs.getInt(_prefMushafPageKey);
    if (savedPage != null && savedPage >= 1 && savedPage <= MushafPage.totalPages) {
      _activeMushafPage = savedPage;
    }

    final raw = prefs.getString(_prefLastReadKey);
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> && mounted) {
        setState(() => _lastRead = LastReadQuran.fromJson(decoded));
      }
    } catch (_) {}
  }

  Future<void> _saveLastRead(LastReadQuran lastRead) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefLastReadKey, jsonEncode(lastRead.toJson()));
    if (lastRead.mushafPage != null) {
      await prefs.setInt(_prefMushafPageKey, lastRead.mushafPage!);
    }
    if (mounted) {
      setState(() {
        _lastRead = lastRead;
        if (lastRead.mushafPage != null) {
          _activeMushafPage = lastRead.mushafPage!;
        }
      });
    }
  }

  void _filterSurahs(String query) {
    final q = query.trim().toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _filteredSurahs = _allSurahs;
      } else {
        _filteredSurahs = _allSurahs.where((s) {
          return s.namaLatin.toLowerCase().contains(q) ||
              s.arti.toLowerCase().contains(q) ||
              s.nomor.toString() == q;
        }).toList();
      }
    });
  }

  void _openSurah(int nomor, {int? highlightAyat}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SurahDetailScreen(
          surahNomor: nomor,
          initialHighlightAyat: highlightAyat,
          quranService: _quranService,
          onSaveLastRead: _saveLastRead,
          onOpenInMushaf: (page) {
            Navigator.of(context).pop();
            setState(() {
              _activeMushafPage = page;
              _viewMode = QuranViewMode.mushafBook;
            });
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<QuranViewMode>(
                  segments: const [
                    ButtonSegment<QuranViewMode>(
                      value: QuranViewMode.surahList,
                      icon: Icon(Icons.format_list_numbered_rtl_rounded),
                      label: Text('Daftar Surah'),
                    ),
                    ButtonSegment<QuranViewMode>(
                      value: QuranViewMode.mushafBook,
                      icon: Icon(Icons.auto_stories_rounded),
                      label: Text('Mode Buku (Mushaf 604 Hal)'),
                    ),
                  ],
                  selected: {_viewMode},
                  onSelectionChanged: (selection) {
                    setState(() => _viewMode = selection.first);
                  },
                ),
              ),
              if (_lastRead != null) ...[
                const SizedBox(height: 8),
                Card(
                  color: const Color(0xFF064E3B),
                  child: ListTile(
                    onTap: () {
                      if (_lastRead!.mushafPage != null) {
                        setState(() {
                          _activeMushafPage = _lastRead!.mushafPage!;
                          _viewMode = QuranViewMode.mushafBook;
                        });
                      } else {
                        _openSurah(
                          _lastRead!.surahNomor,
                          highlightAyat: _lastRead!.ayatNomor,
                        );
                      }
                    },
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFD97706),
                      foregroundColor: Colors.white,
                      child: Icon(Icons.bookmark_rounded),
                    ),
                    title: Text(
                      _lastRead!.mushafPage != null
                          ? 'Terakhir Baca: Mushaf Hal. ${_lastRead!.mushafPage}'
                          : 'Terakhir Baca: ${_lastRead!.surahNamaLatin}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      _lastRead!.mushafPage != null
                          ? '${_lastRead!.surahNamaLatin} • Ketuk untuk membuka halaman'
                          : 'Ayat ${_lastRead!.ayatNomor} • Ketuk untuk melanjutkan',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    trailing: Text(
                      _lastRead!.surahNamaArab,
                      style: const TextStyle(
                        fontFamily: 'AmiriNaskh',
                        color: Color(0xFFFBBF24),
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: _viewMode == QuranViewMode.mushafBook
              ? _MushafBookView(
                  key: ValueKey('mushaf_$_activeMushafPage'),
                  initialPage: _activeMushafPage,
                  quranService: _quranService,
                  onSaveLastRead: _saveLastRead,
                  onPageChanged: (p) => _activeMushafPage = p,
                )
              : _buildSurahListBody(theme),
        ),
      ],
    );
  }

  Widget _buildSurahListBody(ThemeData theme) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _allSurahs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.menu_book_rounded,
                  size: 48, color: theme.colorScheme.error),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _loadInitial,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Muat Ulang Al-Qur\'an'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            controller: _searchController,
            onChanged: _filterSurahs,
            decoration: InputDecoration(
              hintText: 'Cari surah (contoh: Al-Kahf, Yasin, 36)...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _searchController.clear();
                        _filterSurahs('');
                      },
                    )
                  : null,
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: _filteredSurahs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final surah = _filteredSurahs[index];
              return Card(
                child: ListTile(
                  onTap: () => _openSurah(surah.nomor),
                  leading: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${surah.nomor}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  title: Text(
                    surah.namaLatin,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${surah.arti} • ${surah.jumlahAyat} Ayat (${surah.tempatTurun})',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: Text(
                    surah.nama,
                    style: TextStyle(
                      fontFamily: 'AmiriNaskh',
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Tampilan Mode Buku / Mushaf Al-Qur'an 604 Halaman (Khat Naskh, RTL PageView).
class _MushafBookView extends StatefulWidget {
  const _MushafBookView({
    super.key,
    required this.initialPage,
    required this.quranService,
    required this.onSaveLastRead,
    required this.onPageChanged,
  });

  final int initialPage;
  final QuranService quranService;
  final Future<void> Function(LastReadQuran) onSaveLastRead;
  final ValueChanged<int> onPageChanged;

  @override
  State<_MushafBookView> createState() => _MushafBookViewState();
}

class _MushafBookViewState extends State<_MushafBookView> {
  late final PageController _pageController;
  late int _currentPage;
  bool _showTranslation = false;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage.clamp(1, MushafPage.totalPages);
    _pageController = PageController(initialPage: _currentPage - 1);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int page) {
    final target = page.clamp(1, MushafPage.totalPages);
    _pageController.animateToPage(
      target - 1,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _showJumpPageDialog() async {
    final ctrl = TextEditingController(text: '$_currentPage');
    final chosen = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buka Halaman Mushaf'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Nomor Halaman (1 - 604)',
            hintText: 'Contoh: 1, 106, 582, 604',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final num = int.tryParse(ctrl.text.trim());
              if (num != null && num >= 1 && num <= MushafPage.totalPages) {
                Navigator.pop(ctx, num);
              }
            },
            child: const Text('Buka'),
          ),
        ],
      ),
    );
    if (chosen != null) {
      _goToPage(chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final paperColor = isDark ? const Color(0xFF0E231C) : const Color(0xFFFFFBF2);
    final frameColor = isDark ? const Color(0xFFD97706) : const Color(0xFF064E3B);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Row(
            children: [
              IconButton.outlined(
                tooltip: 'Halaman Berikutnya (Geser Kanan)',
                onPressed: _currentPage < MushafPage.totalPages
                    ? () => _goToPage(_currentPage + 1)
                    : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showJumpPageDialog,
                  icon: const Icon(Icons.menu_book_rounded, size: 18),
                  label: Text('Halaman $_currentPage / ${MushafPage.totalPages}'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Halaman Sebelumnya (Geser Kiri)',
                onPressed: _currentPage > 1
                    ? () => _goToPage(_currentPage - 1)
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: _showTranslation
                    ? 'Sembunyikan Terjemahan'
                    : 'Tampilkan Terjemahan Halaman',
                onPressed: () =>
                    setState(() => _showTranslation = !_showTranslation),
                icon: Icon(
                  _showTranslation
                      ? Icons.translate_rounded
                      : Icons.translate_outlined,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            reverse: true, // Arah baca buku Mushaf Arab: kanan ke kiri.
            itemCount: MushafPage.totalPages,
            onPageChanged: (index) {
              final pageNum = index + 1;
              setState(() => _currentPage = pageNum);
              widget.onPageChanged(pageNum);
            },
            itemBuilder: (context, index) {
              final pageNumber = index + 1;
              return FutureBuilder<MushafPage>(
                future: widget.quranService.getMushafPage(pageNumber),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError || !snapshot.hasData) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              snapshot.error?.toString() ??
                                  'Gagal memuat halaman Mushaf #$pageNumber.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () => setState(() {}),
                              child: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final page = snapshot.data!;
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                    child: Container(
                      decoration: BoxDecoration(
                        color: paperColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: frameColor, width: 2.2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Container(
                        margin: const EdgeInsets.all(5),
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFFD97706).withValues(alpha: 0.55),
                            width: 1.2,
                          ),
                        ),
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
                                    color: frameColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    'Juz ${page.juz}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: frameColor,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Flexible(
                                  child: Text(
                                    page.surahNames.join(' • '),
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: 'Tandai Halaman Ini Sebagai Terakhir Baca',
                                  icon: const Icon(
                                    Icons.bookmark_add_outlined,
                                    color: Color(0xFFD97706),
                                  ),
                                  onPressed: () async {
                                    final first = page.ayahs.first;
                                    await widget.onSaveLastRead(
                                      LastReadQuran(
                                        surahNomor: first.surahNomor,
                                        surahNamaLatin: first.surahNamaLatin,
                                        surahNamaArab: first.surahNamaArab,
                                        ayatNomor: first.nomorAyat,
                                        savedAtIso:
                                            DateTime.now().toIso8601String(),
                                        mushafPage: page.pageNumber,
                                      ),
                                    );
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Ditandai terakhir baca: Mushaf Halaman ${page.pageNumber}',
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                            const Divider(height: 16),
                            ..._buildMushafSections(page, theme),
                            const SizedBox(height: 14),
                            Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFFD97706),
                                  ),
                                ),
                                child: Text(
                                  '${toArabicIndicDigits(page.pageNumber)}  (${page.pageNumber})',
                                  style: const TextStyle(
                                    fontFamily: 'AmiriNaskh',
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ),
                            if (_showTranslation) ...[
                              const Divider(height: 24),
                              Text(
                                'Terjemahan Halaman ${page.pageNumber}',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...page.ayahs.map(
                                (a) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Text(
                                    '(${a.surahNamaLatin}:${a.nomorAyat}) ${a.terjemahanId}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  List<Widget> _buildMushafSections(MushafPage page, ThemeData theme) {
    final widgets = <Widget>[];
    var currentSurah = -1;
    final buffer = <InlineSpan>[];

    void flushSpans() {
      if (buffer.isEmpty) return;
      widgets.add(
        Directionality(
          textDirection: TextDirection.rtl,
          child: RichText(
            textAlign: TextAlign.justify,
            text: TextSpan(
              style: TextStyle(
                fontFamily: 'AmiriNaskh',
                fontSize: 24,
                height: 2.1,
                color: theme.colorScheme.onSurface,
              ),
              children: List<InlineSpan>.from(buffer),
            ),
          ),
        ),
      );
      buffer.clear();
    }

    for (final ayah in page.ayahs) {
      if (ayah.surahNomor != currentSurah) {
        flushSpans();
        currentSurah = ayah.surahNomor;
        if (ayah.nomorAyat == 1) {
          widgets.add(
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF064E3B).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFD97706).withValues(alpha: 0.6),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    ayah.surahNamaArab,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'AmiriNaskh',
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (ayah.surahNomor != 1 && ayah.surahNomor != 9)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'AmiriNaskh',
                          fontSize: 21,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        }
      }

      buffer.add(TextSpan(text: '${ayah.teksArab} '));
      buffer.add(
        TextSpan(
          text: '﴿${toArabicIndicDigits(ayah.nomorAyat)}﴾ ',
          style: const TextStyle(
            fontFamily: 'AmiriNaskh',
            color: Color(0xFFD97706),
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    flushSpans();
    return widgets;
  }
}

class SurahDetailScreen extends StatefulWidget {
  const SurahDetailScreen({
    super.key,
    required this.surahNomor,
    required this.quranService,
    required this.onSaveLastRead,
    required this.onOpenInMushaf,
    this.initialHighlightAyat,
  });

  final int surahNomor;
  final QuranService quranService;
  final Future<void> Function(LastReadQuran) onSaveLastRead;
  final ValueChanged<int> onOpenInMushaf;
  final int? initialHighlightAyat;

  @override
  State<SurahDetailScreen> createState() => _SurahDetailScreenState();
}

class _SurahDetailScreenState extends State<SurahDetailScreen> {
  final AudioPlayer _murottalPlayer = AudioPlayer();
  final GlobalKey _bookmarkedAyatKey = GlobalKey();

  SurahDetail? _detail;
  bool _isLoading = true;
  String? _error;
  bool _showTransliteration = true;
  bool _isPlaying = false;
  int? _playingAyatNomor;
  int? _bookmarkedAyat;

  @override
  void initState() {
    super.initState();
    _bookmarkedAyat = widget.initialHighlightAyat;
    NotifikasiAdzanService.instance.registerExternalAudioStopper(() {
      _stopMurottal();
    });
    _murottalPlayer.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() {
        _isPlaying = state == PlayerState.playing;
        if (!_isPlaying && state == PlayerState.completed) {
          _playingAyatNomor = null;
        }
      });
    });
    _loadDetail();
  }

  @override
  void dispose() {
    NotifikasiAdzanService.instance.registerExternalAudioStopper(null);
    _murottalPlayer.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final detail = await widget.quranService.getDetailSurah(widget.surahNomor);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _isLoading = false;
      });
      if (widget.initialHighlightAyat != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = _bookmarkedAyatKey.currentContext;
          if (ctx != null) {
            Scrollable.ensureVisible(
              ctx,
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
            );
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _playAudio(String? url, {int? ayatNomor}) async {
    if (url == null || url.isEmpty) return;

    await NotifikasiAdzanService.instance.stopAdzan();

    if (_isPlaying && _playingAyatNomor == ayatNomor) {
      await _stopMurottal();
      return;
    }

    await _murottalPlayer.stop();
    setState(() {
      _playingAyatNomor = ayatNomor;
    });
    try {
      await _murottalPlayer.play(UrlSource(url));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memutar murottal: $e')),
      );
    }
  }

  Future<void> _stopMurottal() async {
    try {
      await _murottalPlayer.stop();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isPlaying = false;
        _playingAyatNomor = null;
      });
    }
  }

  Future<void> _markLastRead(AyatItem ayat) async {
    final summary = _detail?.summary;
    if (summary == null) return;
    await widget.onSaveLastRead(
      LastReadQuran(
        surahNomor: summary.nomor,
        surahNamaLatin: summary.namaLatin,
        surahNamaArab: summary.nama,
        ayatNomor: ayat.nomorAyat,
        savedAtIso: DateTime.now().toIso8601String(),
      ),
    );
    if (!mounted) return;
    setState(() => _bookmarkedAyat = ayat.nomorAyat);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Ditandai terakhir baca: ${summary.namaLatin} ayat ${ayat.nomorAyat}',
        ),
      ),
    );
  }

  Future<void> _openThisSurahInBookMode() async {
    final page =
        await widget.quranService.getSurahStartPage(widget.surahNomor);
    if (!mounted) return;
    widget.onOpenInMushaf(page);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = _detail?.summary;

    return Scaffold(
      appBar: AppBar(
        title: Text(summary?.namaLatin ?? 'Memuat Surah...'),
        actions: [
          IconButton(
            tooltip: 'Buka di Mode Buku (Mushaf)',
            icon: const Icon(Icons.auto_stories_rounded),
            onPressed: _openThisSurahInBookMode,
          ),
          IconButton(
            tooltip: _showTransliteration
                ? 'Sembunyikan Transliterasi Latin'
                : 'Tampilkan Transliterasi Latin',
            icon: Icon(
              _showTransliteration
                  ? Icons.subtitles_rounded
                  : Icons.subtitles_off_rounded,
            ),
            onPressed: () {
              setState(() => _showTransliteration = !_showTransliteration);
            },
          ),
          if (summary?.preferredAudioUrl != null)
            IconButton(
              tooltip: _isPlaying && _playingAyatNomor == null
                  ? 'Hentikan Murottal Surah'
                  : 'Putar Murottal Penuh',
              icon: Icon(
                _isPlaying && _playingAyatNomor == null
                    ? Icons.stop_circle_rounded
                    : Icons.play_circle_fill_rounded,
              ),
              onPressed: () => _playAudio(summary!.preferredAudioUrl),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _loadDetail,
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 920),
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _detail!.ayat.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return _buildSurahHeader(summary!, theme);
                        }
                        final ayat = _detail!.ayat[index - 1];
                        final isBookmarked = _bookmarkedAyat == ayat.nomorAyat;
                        final isThisPlaying =
                            _isPlaying && _playingAyatNomor == ayat.nomorAyat;

                        return Card(
                          key: isBookmarked ? _bookmarkedAyatKey : null,
                          margin: const EdgeInsets.only(bottom: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: isBookmarked
                                  ? const Color(0xFFD97706)
                                  : theme.colorScheme.outlineVariant
                                      .withValues(alpha: 0.4),
                              width: isBookmarked ? 1.6 : 1,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 15,
                                      backgroundColor: theme.colorScheme.primary
                                          .withValues(alpha: 0.14),
                                      child: Text(
                                        '${ayat.nomorAyat}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      tooltip: isThisPlaying
                                          ? 'Hentikan Audio Ayat'
                                          : 'Putar Audio Ayat',
                                      icon: Icon(
                                        isThisPlaying
                                            ? Icons.stop_rounded
                                            : Icons.play_arrow_rounded,
                                      ),
                                      onPressed: () => _playAudio(
                                        ayat.preferredAudioUrl,
                                        ayatNomor: ayat.nomorAyat,
                                      ),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _markLastRead(ayat),
                                      icon: Icon(
                                        isBookmarked
                                            ? Icons.bookmark_rounded
                                            : Icons.bookmark_border_rounded,
                                        size: 18,
                                        color: isBookmarked
                                            ? const Color(0xFFD97706)
                                            : null,
                                      ),
                                      label: Text(
                                        isBookmarked
                                            ? 'Terakhir Baca'
                                            : 'Tandai Terakhir Baca',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  ayat.teksArab,
                                  textAlign: TextAlign.right,
                                  textDirection: TextDirection.rtl,
                                  style: const TextStyle(
                                    fontFamily: 'AmiriNaskh',
                                    fontSize: 28,
                                    height: 2.05,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                if (_showTransliteration) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    ayat.teksLatin,
                                    style: TextStyle(
                                      color: theme.colorScheme.primary,
                                      fontStyle: FontStyle.italic,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Text(
                                  ayat.teksIndonesia,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
    );
  }

  Widget _buildSurahHeader(SurahSummary summary, ThemeData theme) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF064E3B), Color(0xFF047857)],
        ),
      ),
      child: Column(
        children: [
          Text(
            summary.nama,
            style: const TextStyle(
              fontFamily: 'AmiriNaskh',
              color: Color(0xFFFBBF24),
              fontSize: 32,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${summary.namaLatin} • ${summary.arti}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${summary.tempatTurun} • ${summary.jumlahAyat} Ayat',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          if (summary.nomor != 1 && summary.nomor != 9) ...[
            const Divider(color: Colors.white24, height: 22),
            const Text(
              'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
              style: TextStyle(
                fontFamily: 'AmiriNaskh',
                color: Colors.white,
                fontSize: 25,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
