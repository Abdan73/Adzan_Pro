import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/jadwal_sholat.dart';
import '../services/location_service.dart';
import '../services/myquran_service.dart';
import '../services/notifikasi_adzan_service.dart';
import '../widgets/iconic_mosque_logo.dart';
import '../widgets/mosque_background.dart';
import 'jadwal_tab.dart';
import 'kiblat_tab.dart';
import 'quran_tab.dart';
import 'maktabah_tab.dart';

/// Kerangka navigasi utama أَرِحْنَا بِالصَّلَاةِ (AdzanPro).
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.themeMode,
    required this.onToggleTheme,
  });

  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const String _prefCityKey = 'selected_kota_v1';
  static const String _prefManualCityKey = 'selected_kota_manual_v1';
  static const String _prefPrayerTogglesKey = 'prayer_adzan_toggles_v1';

  final MyQuranService _myQuranService = MyQuranService();
  final LocationService _locationService = LocationService();
  final NotifikasiAdzanService _adzanService = NotifikasiAdzanService.instance;

  int _selectedIndex = 0;
  DateTime _now = DateTime.now();
  Timer? _ticker;

  KotaKabupaten? _selectedKota;
  bool _manualCitySelected = false;
  JadwalSholat? _jadwal;
  JadwalSholat? _jadwalBesok;
  List<JadwalSholat> _jadwalHorizon = const [];
  bool _isLoadingJadwal = true;
  String? _jadwalError;
  int _scheduledCount = 0;
  Timer? _locationRefreshTimer;

  final Map<String, bool> _enabledPrayers = Map<String, bool>.from(
    JadwalSholat.defaultToggleMap,
  );

  @override
  void initState() {
    super.initState();
    _initStateAsync();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final current = DateTime.now();
      final dayChanged =
          current.day != _now.day ||
          current.month != _now.month ||
          current.year != _now.year;

      if (mounted) {
        setState(() => _now = current);
      }

      if (dayChanged) {
        _loadJadwal();
      }

      if (_jadwal != null) {
        _adzanService.tryTriggerForegroundAdzan(
          jadwal: _jadwal!,
          enabledPrayers: _enabledPrayers,
          now: current,
        );
      }
    });
    _locationRefreshTimer = Timer.periodic(
      const Duration(minutes: 15),
      (_) => _refreshLocationFromGps(),
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _locationRefreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _initStateAsync() async {
    await _adzanService.initialize();
    await _loadSavedPreferences();
    await _loadJadwal();
  }

  Future<void> _loadSavedPreferences() async {
    final prefs = await SharedPreferences.getInstance();

    _manualCitySelected = prefs.getBool(_prefManualCityKey) ?? false;
    final rawCity = prefs.getString(_prefCityKey);
    if (rawCity != null) {
      try {
        final decoded = jsonDecode(rawCity);
        if (decoded is Map<String, dynamic>) {
          _selectedKota = KotaKabupaten.fromJson(decoded);
        }
      } catch (_) {}
    }

    final rawToggles = prefs.getString(_prefPrayerTogglesKey);
    if (rawToggles != null) {
      try {
        final decoded = jsonDecode(rawToggles);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            if (v is bool) _enabledPrayers[k.toString()] = v;
          });
        }
      } catch (_) {}
    }
  }

  Future<void> _saveKota(KotaKabupaten kota, {bool isManual = false}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefCityKey, jsonEncode(kota.toJson()));
    await prefs.setBool(_prefManualCityKey, isManual);
    if (mounted) {
      setState(() {
        _selectedKota = kota;
        _manualCitySelected = isManual;
      });
    }
  }

  Future<KotaKabupaten?> _detectGpsKota() async {
    final detected = await _locationService.detectCoordinates(
      requestPermissionIfDenied: true,
    );
    if (detected.source != LocationSourceType.gps ||
        detected.cityName == null ||
        detected.cityName!.trim().isEmpty) {
      return null;
    }

    var city = detected.cityName!
        .trim()
        .replaceAll(
          RegExp(r'^(Kota|Kabupaten|Kab\.?)\s+', caseSensitive: false),
          '',
        )
        .replaceAll(
          RegExp(
            r'\s+(Selatan|Utara|Barat|Timur|Pusat)$',
            caseSensitive: false,
          ),
          '',
        );
    if (city.isEmpty) return null;

    try {
      final results = await _myQuranService.searchKota(city);
      if (results.isEmpty) return null;
      final exact = results.where(
        (k) =>
            k.lokasi.toUpperCase().contains(RegExp.escape(city.toUpperCase())),
      );
      return exact.isNotEmpty ? exact.first : results.first;
    } catch (_) {
      return null;
    }
  }

  Future<void> _refreshLocationFromGps() async {
    if (_manualCitySelected) return;
    final gpsKota = await _detectGpsKota();
    if (gpsKota == null) return;
    if (_selectedKota?.id == gpsKota.id) return;
    await _saveKota(gpsKota, isManual: false);
    await _loadJadwal();
  }

  Future<void> _loadJadwal() async {
    setState(() {
      _isLoadingJadwal = true;
      _jadwalError = null;
    });

    try {
      var kota = _selectedKota;
      if (kota == null) {
        kota =
            await _detectGpsKota() ??
            await _locationService.detectMatchingMyQuranCity(
              _myQuranService,
              requestPermissionIfDenied: false,
            ) ??
            await _myQuranService.fetchDefaultJakarta();
        await _saveKota(kota, isManual: false);
      }

      final today = DateTime.now();
      final tomorrow = today.add(const Duration(days: 1));
      final jadwal = await _myQuranService.getJadwalHarian(
        kota: kota,
        date: today,
      );

      JadwalSholat? besok;
      try {
        besok = await _myQuranService.getJadwalHarian(
          kota: kota,
          date: tomorrow,
        );
      } catch (_) {}

      final initialHorizon = <JadwalSholat>[jadwal, ?besok];
      final count = await _adzanService.scheduleDailyPrayers(
        jadwal: jadwal,
        jadwalBesok: besok,
        enabledPrayers: _enabledPrayers,
        jadwalHorizon: initialHorizon,
      );

      if (!mounted) return;
      setState(() {
        _jadwal = jadwal;
        _jadwalBesok = besok;
        _jadwalHorizon = initialHorizon;
        _scheduledCount = count;
        _isLoadingJadwal = false;
      });

      // Muat horizon 14 hari secara paralel di latar belakang agar tampilan awal instan
      // sekaligus alarm Android tetap terjadwal penuh hingga 2 minggu ke depan.
      unawaited(_loadExtendedHorizonInBackground(kota, today, jadwal, besok));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _jadwalError = e.toString();
        _isLoadingJadwal = false;
      });
    }
  }

  Future<void> _loadExtendedHorizonInBackground(
    KotaKabupaten kota,
    DateTime today,
    JadwalSholat jadwalHariIni,
    JadwalSholat? besok,
  ) async {
    final futures = <Future<JadwalSholat?>>[];
    for (var dayOffset = 2; dayOffset < 14; dayOffset++) {
      final date = today.add(Duration(days: dayOffset));
      futures.add(
        _myQuranService
            .getJadwalHarian(kota: kota, date: date)
            .then<JadwalSholat?>((v) => v)
            .catchError((_) => null),
      );
    }

    final extraDays = await Future.wait(futures);
    final fullHorizon = <JadwalSholat>[
      jadwalHariIni,
      ?besok,
      ...extraDays.whereType<JadwalSholat>(),
    ];

    if (!mounted || _selectedKota?.id != kota.id) return;
    _jadwalHorizon = fullHorizon;
    final count = await _adzanService.scheduleDailyPrayers(
      jadwal: jadwalHariIni,
      jadwalBesok: besok,
      enabledPrayers: _enabledPrayers,
      jadwalHorizon: fullHorizon,
    );
    if (mounted) {
      setState(() => _scheduledCount = count);
    }
  }

  Future<void> _rescheduleAlarms() async {
    if (_jadwal == null) return;
    final count = await _adzanService.scheduleDailyPrayers(
      jadwal: _jadwal!,
      jadwalBesok: _jadwalBesok,
      enabledPrayers: _enabledPrayers,
      jadwalHorizon: _jadwalHorizon,
    );
    if (mounted) {
      setState(() => _scheduledCount = count);
    }
  }

  Future<void> _onTogglePrayer(String key, bool value) async {
    setState(() => _enabledPrayers[key] = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefPrayerTogglesKey, jsonEncode(_enabledPrayers));
    await _rescheduleAlarms();
  }

  Future<void> _onEnableNotificationsAndAudio() async {
    final granted = await _adzanService.enablePersistentReminders();
    await _rescheduleAlarms();
    if (_jadwal != null) {
      await _adzanService.suppressCurrentMinute(
        jadwal: _jadwal!,
        now: DateTime.now(),
      );
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          granted
              ? 'Notifikasi & alarm adzan AKTIF TERUS ($_scheduledCount jadwal terjadwal) sampai Anda menonaktifkannya.'
              : 'Pengingat dalam aplikasi AKTIF TERUS. Berikan izin notifikasi sistem agar muncul saat aplikasi ditutup.',
        ),
      ),
    );
  }

  Future<void> _onDisableNotificationsAndAudio() async {
    await _adzanService.disablePersistentReminders();
    if (mounted) {
      setState(() => _scheduledCount = 0);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Semua notifikasi & alarm adzan telah dinonaktifkan.'),
        ),
      );
    }
  }

  Future<void> _openCitySearchSheet() async {
    final chosen = await showModalBottomSheet<KotaKabupaten>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CitySearchSheet(
        service: _myQuranService,
        locationService: _locationService,
      ),
    );

    if (chosen != null) {
      await _saveKota(chosen, isManual: true);
      await _loadJadwal();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final pages = [
      JadwalTab(
        selectedKota: _selectedKota,
        jadwal: _jadwal,
        isLoading: _isLoadingJadwal,
        errorMessage: _jadwalError,
        now: _now,
        enabledPrayers: _enabledPrayers,
        scheduledCount: _scheduledCount,
        onRetry: _loadJadwal,
        onPickCity: _openCitySearchSheet,
        onTogglePrayer: _onTogglePrayer,
        onEnableNotificationsAndAudio: _onEnableNotificationsAndAudio,
        onDisableNotificationsAndAudio: _onDisableNotificationsAndAudio,
        onRescheduleRequested: _rescheduleAlarms,
      ),
      const KiblatTab(),
      const QuranTab(),
      const MaktabahTab(),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 720;

        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 76,
            title: Row(
              children: [
                const IconicMosqueLogo(size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'أَرِحْنَا بِالصَّلَاةِ',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'AmiriNaskh',
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Ubah Tema (Terang/Gelap)',
                onPressed: widget.onToggleTheme,
                icon: Icon(
                  widget.themeMode == ThemeMode.dark
                      ? Icons.light_mode_rounded
                      : Icons.dark_mode_rounded,
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: Stack(
            fit: StackFit.expand,
            children: [
              const MosqueBackground(),
              Column(
                children: [
                  ValueListenableBuilder<AdzanAlertEvent?>(
                    valueListenable: _adzanService.latestAlert,
                    builder: (_, alert, _) {
                      if (alert == null) return const SizedBox.shrink();
                      return Material(
                        color: alert.isPreWarning
                            ? const Color(0xFF047857)
                            : const Color(0xFF064E3B),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                alert.isPreWarning
                                    ? Icons.alarm_rounded
                                    : Icons.notifications_active_rounded,
                                color: const Color(0xFFFBBF24),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  alert.isPreWarning
                                      ? '${alert.minutesBefore} Menit Menuju ${alert.prayerName} (${alert.timeText}) • Bersiap Wudhu & Berjamaah'
                                      : 'Masuk Waktu ${alert.prayerName} (${alert.timeText}) • ${alert.location}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Tutup Peringatan',
                                onPressed: _adzanService.dismissAlert,
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: _adzanService.isAdzanPlaying,
                    builder: (_, playing, _) {
                      if (!playing) return const SizedBox.shrink();
                      return Material(
                        color: const Color(0xFFD97706),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.graphic_eq_rounded,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '${_adzanService.activeAdzanPrayer.value ?? 'Audio Adzan'} sedang berbunyi...',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: const Color(0xFF92400E),
                                ),
                                onPressed: _adzanService.stopAdzan,
                                icon: const Icon(Icons.stop_rounded),
                                label: const Text('Hentikan Adzan'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        if (isDesktop)
                          NavigationRail(
                            selectedIndex: _selectedIndex,
                            onDestinationSelected: (i) =>
                                setState(() => _selectedIndex = i),
                            labelType: NavigationRailLabelType.all,
                            destinations: const [
                              NavigationRailDestination(
                                icon: Icon(Icons.access_time_outlined),
                                selectedIcon: Icon(
                                  Icons.access_time_filled_rounded,
                                ),
                                label: Text('Sholat'),
                              ),
                              NavigationRailDestination(
                                icon: Icon(Icons.explore_outlined),
                                selectedIcon: Icon(Icons.explore_rounded),
                                label: Text('Kiblat'),
                              ),
                              NavigationRailDestination(
                                icon: Icon(Icons.menu_book_outlined),
                                selectedIcon: Icon(Icons.menu_book_rounded),
                                label: Text('Al-Qur\'an'),
                              ),
                              NavigationRailDestination(
                                icon: Icon(Icons.library_books_outlined),
                                selectedIcon: Icon(Icons.library_books_rounded),
                                label: Text('Maktabah'),
                              ),
                            ],
                          ),
                        if (isDesktop) const VerticalDivider(width: 1),
                        Expanded(
                          child: IndexedStack(
                            index: _selectedIndex,
                            children: pages,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          bottomNavigationBar: isDesktop
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (i) =>
                      setState(() => _selectedIndex = i),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.access_time_outlined),
                      selectedIcon: Icon(Icons.access_time_filled_rounded),
                      label: 'Sholat',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.explore_outlined),
                      selectedIcon: Icon(Icons.explore_rounded),
                      label: 'Kiblat',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.menu_book_outlined),
                      selectedIcon: Icon(Icons.menu_book_rounded),
                      label: 'Al-Qur\'an',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.library_books_outlined),
                      selectedIcon: Icon(Icons.library_books_rounded),
                      label: 'Maktabah',
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _CitySearchSheet extends StatefulWidget {
  const _CitySearchSheet({
    required this.service,
    required this.locationService,
  });

  final MyQuranService service;
  final LocationService locationService;

  @override
  State<_CitySearchSheet> createState() => _CitySearchSheetState();
}

class _CitySearchSheetState extends State<_CitySearchSheet> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  List<KotaKabupaten> _results = [];
  bool _loading = true;
  bool _detectingGps = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _search('jakarta');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.service.searchKota(query);
      if (!mounted) return;
      setState(() {
        _results = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _autoDetectCity() async {
    setState(() => _detectingGps = true);
    final kota = await widget.locationService.detectMatchingMyQuranCity(
      widget.service,
      requestPermissionIfDenied: true,
    );
    if (!mounted) return;
    setState(() => _detectingGps = false);
    if (kota != null) {
      Navigator.of(context).pop(kota);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kota otomatis tidak ditemukan. Silakan ketik nama kota secara manual.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.80,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              'Pilih Kota / Kabupaten',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: _detectingGps ? null : _autoDetectCity,
                icon: _detectingGps
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location_rounded),
                label: const Text('Deteksi Kota Otomatis (GPS / Area)'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _controller,
              decoration: const InputDecoration(
                hintText: 'Atau ketik nama kota lain (mis. Bandung, Bontang, Medan)...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
              onChanged: (val) {
                _debounce?.cancel();
                _debounce = Timer(
                  const Duration(milliseconds: 350),
                  () => _search(val),
                );
              },
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: () => _search(_controller.text),
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    )
                  : _results.isEmpty
                  ? const Center(
                      child: Text('Kota atau kabupaten tidak ditemukan.'),
                    )
                  : ListView.builder(
                      itemCount: _results.length,
                      itemBuilder: (context, index) {
                        final kota = _results[index];
                        return ListTile(
                          leading: const Icon(Icons.location_city_rounded),
                          title: Text(kota.lokasi),
                          subtitle: kota.daerah.isEmpty
                              ? null
                              : Text(kota.daerah),
                          onTap: () => Navigator.of(context).pop(kota),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
