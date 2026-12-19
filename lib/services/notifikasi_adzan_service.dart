import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/jadwal_sholat.dart';
import 'custom_audio_storage.dart';

/// Data peringatan adzan / pra-sholat aktif untuk banner dalam aplikasi.
class AdzanAlertEvent {
  const AdzanAlertEvent({
    required this.prayerName,
    required this.timeText,
    required this.location,
    required this.triggeredAt,
    this.isPreWarning = false,
    this.minutesBefore = 0,
  });

  final String prayerName;
  final String timeText;
  final String location;
  final DateTime triggeredAt;
  final bool isPreWarning;
  final int minutesBefore;
}

/// Layanan tunggal untuk manajemen alarm & notifikasi sholat Android/iOS/Desktop/Web,
/// audio adzan kustom (IndexedDB di Web, dokumen lokal di Native), serta suara peringatan pra-adzan.
class NotifikasiAdzanService {
  NotifikasiAdzanService._();

  static final NotifikasiAdzanService instance = NotifikasiAdzanService._();

  static const String _channelId = 'adzan_pro_notification_v5';
  static const String _channelName = 'Adzan Waktu Sholat';
  static const String _channelDesc =
      'Nada adzan AdzanPro saat masuk waktu sholat';

  static const String _preChannelId = 'adzan_pro_pre_warning_v3';
  static const String _preChannelName = 'Peringatan Sebelum Sholat';
  static const String _preChannelDesc =
      'Suara peringatan persiapan sebelum masuk waktu sholat';

  static const String _prefLastTriggeredKey = 'last_triggered_adzan_key';
  static const String _prefLastPreTriggeredKey = 'last_triggered_pre_key';
  static const String _prefUseOnlineAudioKey = 'use_online_adzan_audio';
  static const String _prefPreWarningEnabledKey = 'pre_warning_enabled_v1';
  static const String _prefPreWarningMinutesKey = 'pre_warning_minutes_v1';
  static const String _prefAdzanSourceKey = 'adzan_source_v1';
  static const String _prefMasterEnabledKey = 'adzan_master_enabled_v1';

  static const String customAdzanStorageKey = 'adzan_custom';
  static const String customPreWarningStorageKey = 'pre_warning_custom';

  static const Map<String, String> bundledAdzanPresets = {
    'preset_mekkah': 'Adzan Mekkah',
    'preset_madinah': 'Adzan Madinah',
    'preset_kurdi': 'Adzan Kurdi',
    'preset_tarhim': 'Tarhim',
  };

  static const Map<String, String> bundledAdzanAssetPaths = {
    'preset_mekkah': 'audio/adzan_mekkah.mp3',
    'preset_madinah': 'audio/adzan_madinah.mp3',
    'preset_kurdi': 'audio/adzan_kurdi.mp3',
    'preset_tarhim': 'audio/tarhim.mp3',
  };

  static const Map<String, String> bundledAdzanNativeIds = {
    'preset_mekkah': 'adzan_mekkah',
    'preset_madinah': 'adzan_madinah',
    'preset_kurdi': 'adzan_kurdi',
    'preset_tarhim': 'tarhim',
  };

  /// URL audio adzan Archive.org dengan header CORS `*`.
  static const String onlineAdzanUrl =
      'https://archive.org/download/adhan.notifications/Majed_al_Hamathani_Adhan.mp3';

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  static const MethodChannel _nativeAdzanChannel = MethodChannel(
    'com.adzanpro/native_adzan',
  );
  final AudioPlayer _adzanPlayer = AudioPlayer();

  final ValueNotifier<bool> isAdzanPlaying = ValueNotifier<bool>(false);
  final ValueNotifier<String?> activeAdzanPrayer = ValueNotifier<String?>(null);
  final ValueNotifier<bool> useOnlineAudio = ValueNotifier<bool>(false);
  final ValueNotifier<bool> notificationsReady = ValueNotifier<bool>(false);
  final ValueNotifier<bool> masterReminderEnabled = ValueNotifier<bool>(false);
  final ValueNotifier<bool> exactAlarmsReady = ValueNotifier<bool>(false);
  final ValueNotifier<bool> nativeAlarmsReady = ValueNotifier<bool>(false);
  final ValueNotifier<bool> batteryOptimizationReady = ValueNotifier<bool>(
    false,
  );
  final ValueNotifier<bool> dndAccessReady = ValueNotifier<bool>(false);
  final ValueNotifier<bool> fullScreenIntentReady = ValueNotifier<bool>(false);
  final ValueNotifier<String?> audioStatusNote = ValueNotifier<String?>(null);
  final ValueNotifier<AdzanAlertEvent?> latestAlert =
      ValueNotifier<AdzanAlertEvent?>(null);

  final ValueNotifier<StoredCustomAudio?> customAdzanAudio =
      ValueNotifier<StoredCustomAudio?>(null);
  final ValueNotifier<StoredCustomAudio?> customPreWarningAudio =
      ValueNotifier<StoredCustomAudio?>(null);
  final ValueNotifier<bool> preWarningEnabled = ValueNotifier<bool>(true);
  final ValueNotifier<int> preWarningMinutes = ValueNotifier<int>(10);
  final ValueNotifier<String> adzanSource = ValueNotifier<String>(
    'preset_mekkah',
  );

  final List<Timer> _webTimers = [];
  Timer? _simulationTimer;
  bool _initialized = false;
  bool _tzInitialized = false;
  bool _audioUnlockedOnWeb = false;
  String? _lastTriggeredMinuteKey;
  String? _lastPreTriggeredMinuteKey;
  VoidCallback? _onAdzanStartedHook;

  void registerExternalAudioStopper(VoidCallback? callback) {
    _onAdzanStartedHook = callback;
  }

  Future<void> initialize() async {
    if (_initialized) return;

    _ensureTimeZoneInitialized();

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            usageType: AndroidUsageType.notificationRingtone,
            contentType: AndroidContentType.music,
            audioFocus: AndroidAudioFocus.gainTransient,
          ),
        ),
      );
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _nativeAdzanChannel.setMethodCallHandler((call) async {
        if (call.method == 'stopAdzanFromVolumeKey') {
          await stopAdzan();
          return true;
        }
        return null;
      });
    }

    final prefs = await SharedPreferences.getInstance();
    _lastTriggeredMinuteKey = prefs.getString(_prefLastTriggeredKey);
    _lastPreTriggeredMinuteKey = prefs.getString(_prefLastPreTriggeredKey);
    useOnlineAudio.value = prefs.getBool(_prefUseOnlineAudioKey) ?? false;
    preWarningEnabled.value = prefs.getBool(_prefPreWarningEnabledKey) ?? true;
    preWarningMinutes.value = prefs.getInt(_prefPreWarningMinutesKey) ?? 10;
    masterReminderEnabled.value = prefs.getBool(_prefMasterEnabledKey) ?? false;
    final savedAdzanSource =
        prefs.getString(_prefAdzanSourceKey) ?? 'preset_mekkah';
    adzanSource.value = savedAdzanSource == 'builtin'
        ? 'preset_mekkah'
        : savedAdzanSource;

    // Muat suara adzan & suara peringatan kustom dari IndexedDB (Web) atau file lokal (Native).
    try {
      customAdzanAudio.value = await CustomAudioStorage.loadAudio(
        customAdzanStorageKey,
      );
      customPreWarningAudio.value = await CustomAudioStorage.loadAudio(
        customPreWarningStorageKey,
      );
    } catch (e) {
      debugPrint('Gagal memuat audio kustom tersimpan: $e');
    }

    _adzanPlayer.onPlayerStateChanged.listen((state) {
      final playing = state == PlayerState.playing;
      isAdzanPlaying.value = playing;
      if (!playing && state != PlayerState.paused) {
        activeAdzanPrayer.value = null;
      }
    });

    _adzanPlayer.onPlayerComplete.listen((_) {
      isAdzanPlaying.value = false;
      activeAdzanPrayer.value = null;
    });

    _adzanPlayer.eventStream.listen(
      (_) {},
      onError: (Object error) {
        debugPrint('Audio stream error (fallback ke adzan bawaan): $error');
        _fallbackToBuiltInAdzan();
      },
    );

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const linuxSettings = LinuxInitializationSettings(
      defaultActionName: 'Buka AdzanPro',
    );
    const windowsSettings = WindowsInitializationSettings(
      appName: 'AdzanPro',
      appUserModelId: 'com.adzanpro.adzan_pro',
      guid: 'd7a4f4a8-9b7a-4b4e-8f58-87c1e6b3f101',
    );
    const webSettings = WebInitializationSettings();

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
      linux: linuxSettings,
      windows: windowsSettings,
      web: webSettings,
    );

    try {
      final ok = await _notifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (response) {
          if (response.actionId == 'stop_adzan') {
            stopAdzan();
          }
        },
      );
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await _createAndroidNotificationChannels();
        await refreshAndroidCapabilities();
        final androidPlugin = _notifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        exactAlarmsReady.value =
            (await androidPlugin?.canScheduleExactNotifications()) ?? false;
      }
      if (kIsWeb) {
        final webPlugin = _notifications
            .resolvePlatformSpecificImplementation<
              WebFlutterLocalNotificationsPlugin
            >();
        notificationsReady.value =
            webPlugin?.permissionStatus == WebNotificationPermission.granted;
      } else {
        notificationsReady.value = ok ?? true;
      }
    } catch (e) {
      debugPrint('Inisialisasi notifikasi dilewati pada lingkungan ini: $e');
      notificationsReady.value = false;
    }

    _initialized = true;
  }

  Future<void> _createAndroidNotificationChannels() async {
    try {
      final androidPlugin = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDesc,
          importance: Importance.max,
          playSound: false,
          audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
        ),
      );
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _preChannelId,
          _preChannelName,
          description: _preChannelDesc,
          importance: Importance.high,
          playSound: false,
        ),
      );
    } catch (e) {
      debugPrint('Gagal membuat channel notifikasi Android: $e');
    }
  }

  void _ensureTimeZoneInitialized() {
    if (_tzInitialized) return;
    tz_data.initializeTimeZones();
    tz.setLocalLocation(_resolveLocalLocation());
    _tzInitialized = true;
  }

  tz.Location _resolveLocalLocation() {
    final offset = DateTime.now().timeZoneOffset;
    if (offset.inHours == 7) {
      return tz.getLocation('Asia/Jakarta');
    }
    if (offset.inHours == 8) {
      return tz.getLocation('Asia/Makassar');
    }
    if (offset.inHours == 9) {
      return tz.getLocation('Asia/Jayapura');
    }

    for (final loc in tz.timeZoneDatabase.locations.values) {
      if (loc.currentTimeZone.offset == offset) {
        return loc;
      }
    }
    return tz.UTC;
  }

  Future<void> setUseOnlineAudio(bool value) async {
    useOnlineAudio.value = value;
    adzanSource.value = value ? 'online' : bundledAdzanPresets.keys.first;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefUseOnlineAudioKey, value);
    await prefs.setString(_prefAdzanSourceKey, adzanSource.value);
  }

  Future<void> setAdzanSource(String source) async {
    adzanSource.value = source;
    useOnlineAudio.value = source == 'online';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefAdzanSourceKey, source);
    await prefs.setBool(_prefUseOnlineAudioKey, source == 'online');
  }

  Future<void> setPreWarningEnabled(bool value) async {
    preWarningEnabled.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefPreWarningEnabledKey, value);
  }

  Future<void> setPreWarningMinutes(int minutes) async {
    preWarningMinutes.value = minutes;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefPreWarningMinutesKey, minutes);
  }

  /// Mengaktifkan pengingat adzan secara permanen sampai pengguna menonaktifkannya.
  Future<bool> enablePersistentReminders() async {
    final granted = await requestPermissionsAndWarmupAudio();
    masterReminderEnabled.value = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefMasterEnabledKey, true);
    return granted;
  }

  /// Menonaktifkan semua pengingat adzan (native Android, notifikasi terjadwal, web timer, dan audio).
  Future<void> disablePersistentReminders() async {
    await initialize();
    masterReminderEnabled.value = false;
    nativeAlarmsReady.value = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefMasterEnabledKey, false);

    await _cancelPrayerNotifications();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _nativeAdzanChannel.invokeMethod<void>('cancelAlarms');
      } catch (e) {
        debugPrint('Gagal membatalkan alarm native Android: $e');
      }
    }
    await stopAdzan();
    audioStatusNote.value = 'Pengingat & alarm adzan dinonaktifkan.';
  }

  /// Memilih file audio dari perangkat (MP3/WAV/OGG/M4A) dan menyimpannya ke IndexedDB / lokal.
  Future<StoredCustomAudio?> pickAndSaveCustomAudio({
    required bool isPreWarning,
  }) async {
    await initialize();
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['mp3', 'wav', 'ogg', 'm4a', 'aac'],
    );

    if (result.isEmpty) return null;
    final picked = result.first;
    final Uint8List bytes;
    try {
      bytes = await picked.readAsBytes();
    } catch (e) {
      audioStatusNote.value =
          'Gagal membaca isi file audio. Pastikan file dapat diakses.';
      debugPrint('Gagal membaca audio pilihan: $e');
      return null;
    }

    final key = isPreWarning
        ? customPreWarningStorageKey
        : customAdzanStorageKey;
    final stored = await CustomAudioStorage.saveAudio(
      key: key,
      fileName: picked.name,
      bytes: bytes,
    );

    if (isPreWarning) {
      customPreWarningAudio.value = stored;
      audioStatusNote.value =
          'Suara peringatan kustom "${stored.fileName}" tersimpan.';
    } else {
      customAdzanAudio.value = stored;
      audioStatusNote.value =
          'Suara adzan kustom "${stored.fileName}" tersimpan.';
    }

    return stored;
  }

  Future<void> clearCustomAudio({required bool isPreWarning}) async {
    final key = isPreWarning
        ? customPreWarningStorageKey
        : customAdzanStorageKey;
    await CustomAudioStorage.deleteAudio(key);
    if (isPreWarning) {
      customPreWarningAudio.value = null;
      audioStatusNote.value = 'Suara peringatan dikembalikan ke nada bawaan.';
    } else {
      customAdzanAudio.value = null;
      audioStatusNote.value = 'Suara adzan dikembalikan ke audio bawaan.';
    }
  }

  Future<bool> requestPermissionsAndWarmupAudio() async {
    await initialize();

    var granted = true;
    var exactGranted = true;
    try {
      if (kIsWeb) {
        final webPlugin = _notifications
            .resolvePlatformSpecificImplementation<
              WebFlutterLocalNotificationsPlugin
            >();
        granted = (await webPlugin?.requestNotificationsPermission()) ?? false;
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _notifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final notifOk =
            (await androidPlugin?.requestNotificationsPermission()) ?? true;
        exactGranted =
            (await androidPlugin?.canScheduleExactNotifications()) ?? false;
        if (!exactGranted) {
          exactGranted =
              (await androidPlugin?.requestExactAlarmsPermission()) ?? false;
        }
        await androidPlugin?.requestFullScreenIntentPermission();
        await _createAndroidNotificationChannels();
        granted = notifOk;
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosPlugin = _notifications
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        granted =
            (await iosPlugin?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            )) ??
            true;
      } else if (defaultTargetPlatform == TargetPlatform.macOS) {
        final macPlugin = _notifications
            .resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin
            >();
        granted =
            (await macPlugin?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            )) ??
            true;
      }
    } catch (e) {
      debugPrint('Gagal meminta izin notifikasi: $e');
      granted = false;
    }

    notificationsReady.value = granted;
    exactAlarmsReady.value = exactGranted;
    await refreshAndroidCapabilities();
    await _unlockAudioContext();
    return granted;
  }

  /// Menandai waktu sholat/pra-sholat yang sedang berjalan agar aktivasi
  /// tidak memicu adzan langsung pada menit yang sama.
  Future<void> suppressCurrentMinute({
    required JadwalSholat jadwal,
    required DateTime now,
  }) async {
    final hhmm =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final prefs = await SharedPreferences.getInstance();

    for (final slot in jadwal.toSlots(now)) {
      if (slot.timeText == hhmm) {
        final minuteKey = '${jadwal.dateIso}_${slot.key}';
        _lastTriggeredMinuteKey = minuteKey;
        await prefs.setString(_prefLastTriggeredKey, minuteKey);
      }

      if (preWarningEnabled.value && preWarningMinutes.value > 0) {
        final preDt = slot.dateTime.subtract(
          Duration(minutes: preWarningMinutes.value),
        );
        final preHhmm =
            '${preDt.hour.toString().padLeft(2, '0')}:${preDt.minute.toString().padLeft(2, '0')}';
        if (preHhmm == hhmm &&
            preDt.year == now.year &&
            preDt.month == now.month &&
            preDt.day == now.day) {
          final preKey = 'pre_${jadwal.dateIso}_${slot.key}';
          _lastPreTriggeredMinuteKey = preKey;
          await prefs.setString(_prefLastPreTriggeredKey, preKey);
        }
      }
    }
  }

  Future<void> openExactAlarmSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await _nativeAdzanChannel.invokeMethod<void>('openExactAlarmSettings');
  }

  Future<void> refreshAndroidCapabilities() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final raw = await _nativeAdzanChannel.invokeMethod<Map<Object?, Object?>>(
        'getAndroidCapabilities',
      );
      exactAlarmsReady.value = raw?['exactAlarms'] == true;
      batteryOptimizationReady.value = raw?['batteryOptimized'] == true;
      dndAccessReady.value = raw?['dndAccess'] == true;
      fullScreenIntentReady.value = raw?['fullScreenIntent'] == true;
    } catch (e) {
      debugPrint('Gagal membaca kemampuan Android alarm: $e');
    }
  }

  Future<void> openBatteryOptimizationSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await _nativeAdzanChannel.invokeMethod<void>(
      'openBatteryOptimizationSettings',
    );
  }

  Future<void> openDndSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await _nativeAdzanChannel.invokeMethod<void>('openDndSettings');
  }

  Future<void> openFullScreenIntentSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await _nativeAdzanChannel.invokeMethod<void>(
      'openFullScreenIntentSettings',
    );
  }

  Future<void> _unlockAudioContext() async {
    if (_audioUnlockedOnWeb && kIsWeb) return;
    try {
      await _adzanPlayer
          .setReleaseMode(ReleaseMode.stop)
          .timeout(const Duration(seconds: 2));
      await _adzanPlayer.setVolume(1.0).timeout(const Duration(seconds: 2));
      _audioUnlockedOnWeb = true;
      audioStatusNote.value ??= 'Audio alarm & adzan siap diputar.';
    } catch (e) {
      try {
        await _adzanPlayer.setVolume(1.0).timeout(const Duration(seconds: 1));
      } catch (_) {}
      debugPrint('Warmup audio dilewati: $e');
    }
  }

  NotificationDetails _buildNotificationDetails({required bool isPreWarning}) {
    final androidDetails = AndroidNotificationDetails(
      isPreWarning ? _preChannelId : _channelId,
      isPreWarning ? _preChannelName : _channelName,
      channelDescription: isPreWarning ? _preChannelDesc : _channelDesc,
      importance: isPreWarning ? Importance.high : Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.alarm,
      fullScreenIntent: !isPreWarning,
      enableVibration: true,
      visibility: NotificationVisibility.public,
      audioAttributesUsage: isPreWarning
          ? AudioAttributesUsage.notification
          : AudioAttributesUsage.notificationRingtone,
      playSound: false,
      actions: isPreWarning
          ? const <AndroidNotificationAction>[]
          : const <AndroidNotificationAction>[
              AndroidNotificationAction(
                'stop_adzan',
                'Hentikan Adzan',
                showsUserInterface: true,
              ),
            ],
    );

    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentList: true,
      presentSound: true,
    );

    const windowsDetails = WindowsNotificationDetails();
    const linuxDetails = LinuxNotificationDetails();
    const webDetails = WebNotificationDetails(requireInteraction: true);

    return NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
      windows: windowsDetails,
      linux: linuxDetails,
      web: webDetails,
    );
  }

  /// Menjadwalkan alarm waktu sholat DAN peringatan pra-sholat untuk hari ini + horizon mendatang
  /// hanya jika pengingat adzan sedang diaktifkan pengguna.
  Future<int> scheduleDailyPrayers({
    required JadwalSholat jadwal,
    required Map<String, bool> enabledPrayers,
    JadwalSholat? jadwalBesok,
    List<JadwalSholat>? jadwalHorizon,
  }) async {
    await initialize();
    await _cancelPrayerNotifications();

    if (!masterReminderEnabled.value) {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        try {
          await _nativeAdzanChannel.invokeMethod<void>('cancelAlarms');
        } catch (_) {}
        nativeAlarmsReady.value = false;
      }
      return 0;
    }

    final now = DateTime.now();
    var scheduledCount = 0;

    final horizon = jadwalHorizon ?? <JadwalSholat>[jadwal, ?jadwalBesok];

    for (var dayIndex = 0; dayIndex < horizon.length; dayIndex++) {
      final scheduleDate = now.add(Duration(days: dayIndex));
      final dayJadwal = horizon[dayIndex];
      final slots = dayJadwal.toSlots(scheduleDate);

      for (final slot in slots) {
        final isEnabled = enabledPrayers[slot.key] ?? false;
        if (!isEnabled) continue;

        if (preWarningEnabled.value && preWarningMinutes.value > 0) {
          final preTime = slot.dateTime.subtract(
            Duration(minutes: preWarningMinutes.value),
          );
          if (preTime.isAfter(now)) {
            final preId = 2000 + dayIndex * 100 + (slot.notificationId - 100);
            final ok = await _scheduleSingleNotification(
              id: preId,
              when: preTime,
              title:
                  '${preWarningMinutes.value} Menit Menuju ${slot.label} — ${dayJadwal.lokasi}',
              body:
                  'Bersiaplah untuk wudhu & sholat berjamaah (${slot.timeText}). أَرِحْنَا بِالصَّلَاةِ',
              payload: 'pre_${slot.key}',
              isPreWarning: true,
              onWebFire: () => _firePreWarning(
                slot: slot,
                lokasi: dayJadwal.lokasi,
                minutesBefore: preWarningMinutes.value,
                now: DateTime.now(),
                dateIso: dayJadwal.dateIso,
              ),
            );
            if (ok) scheduledCount++;
          }
        }

        if (slot.dateTime.isAfter(now)) {
          final mainId = 1000 + dayIndex * 100 + (slot.notificationId - 100);
          final ok = await _scheduleSingleNotification(
            id: mainId,
            when: slot.dateTime,
            title: 'Waktu ${slot.label} — ${dayJadwal.lokasi}',
            body:
                'Pukul ${slot.timeText} • أَرِحْنَا بِالصَّلَاةِ (Mari tunaikan sholat).',
            payload: slot.key,
            isPreWarning: false,
            onWebFire: () => tryTriggerForegroundAdzan(
              jadwal: dayJadwal,
              enabledPrayers: enabledPrayers,
              now: DateTime.now(),
            ),
          );
          if (ok) scheduledCount++;
        }
      }
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      nativeAlarmsReady.value = await _scheduleNativeAndroidAlarms(
        horizon: horizon,
        now: now,
        enabledPrayers: enabledPrayers,
      );
    }

    return scheduledCount;
  }

  Future<bool> _scheduleNativeAndroidAlarms({
    required List<JadwalSholat> horizon,
    required DateTime now,
    required Map<String, bool> enabledPrayers,
  }) async {
    final alarms = <Map<String, dynamic>>[];

    for (var dayIndex = 0; dayIndex < horizon.length; dayIndex++) {
      final dayJadwal = horizon[dayIndex];
      final scheduleDate = now.add(Duration(days: dayIndex));
      for (final slot in dayJadwal.toSlots(scheduleDate)) {
        if (!(enabledPrayers[slot.key] ?? false)) continue;

        if (preWarningEnabled.value && preWarningMinutes.value > 0) {
          final trigger = slot.dateTime.subtract(
            Duration(minutes: preWarningMinutes.value),
          );
          if (trigger.isAfter(now)) {
            alarms.add({
              'triggerAtMillis': trigger.millisecondsSinceEpoch,
              'title':
                  '${preWarningMinutes.value} Menit Menuju ${slot.label} — ${dayJadwal.lokasi}',
              'body':
                  'Bersiaplah untuk wudhu & sholat berjamaah (${slot.timeText}).',
              'prayer': slot.label,
              'preWarning': true,
              'audioPath': customPreWarningAudio.value?.filePath,
            });
          }
        }

        if (slot.dateTime.isAfter(now)) {
          alarms.add({
            'triggerAtMillis': slot.dateTime.millisecondsSinceEpoch,
            'title': 'Waktu ${slot.label} — ${dayJadwal.lokasi}',
            'body': 'Pukul ${slot.timeText} • أَرِحْنَا بِالصَّلَاةِ',
            'prayer': slot.label,
            'preWarning': false,
            'audioPath': adzanSource.value == 'custom'
                ? customAdzanAudio.value?.filePath
                : 'preset:${bundledAdzanNativeIds[adzanSource.value] ?? 'adzan_mekkah'}',
          });
        }
      }
    }

    try {
      final result = await _nativeAdzanChannel
          .invokeMethod<Map<Object?, Object?>>('scheduleAlarms', {
            'alarms': alarms,
          });
      final scheduledCount = (result?['scheduledCount'] as num?)?.toInt() ?? 0;
      exactAlarmsReady.value = result?['exactPermission'] == true;
      return scheduledCount > 0;
    } catch (e) {
      debugPrint('Gagal menjadwalkan alarm native Android: $e');
      return false;
    }
  }

  Future<bool> _scheduleSingleNotification({
    required int id,
    required DateTime when,
    required String title,
    required String body,
    required String payload,
    required bool isPreWarning,
    required VoidCallback onWebFire,
  }) async {
    final now = DateTime.now();
    if (!when.isAfter(now)) return false;

    if (kIsWeb) {
      final delay = when.difference(now);
      _webTimers.add(Timer(delay, onWebFire));
      return true;
    }

    if (defaultTargetPlatform == TargetPlatform.linux) {
      return false;
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return true;
    }

    final tzTime = tz.TZDateTime.from(when, tz.local);
    final details = _buildNotificationDetails(isPreWarning: isPreWarning);

    try {
      await _notifications.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tzTime,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: payload,
      );
      return true;
    } catch (e) {
      if (defaultTargetPlatform == TargetPlatform.android) {
        try {
          await _notifications.zonedSchedule(
            id: id,
            title: title,
            body: body,
            scheduledDate: tzTime,
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: payload,
          );
          return true;
        } catch (inner) {
          debugPrint('Gagal menjadwalkan notifikasi #$id: $inner');
        }
      } else {
        debugPrint('Gagal menjadwalkan notifikasi #$id: $e');
      }
    }
    return false;
  }

  Future<void> _cancelPrayerNotifications() async {
    for (final t in _webTimers) {
      t.cancel();
    }
    _webTimers.clear();

    for (var dayIndex = 0; dayIndex < 14; dayIndex++) {
      for (var slotIndex = 0; slotIndex < 8; slotIndex++) {
        try {
          await _notifications.cancel(id: 1000 + dayIndex * 100 + slotIndex);
          await _notifications.cancel(id: 2000 + dayIndex * 100 + slotIndex);
        } catch (_) {}
      }
    }

    for (var i = 0; i < JadwalSholat.orderedKeys.length; i++) {
      for (final base in const [100, 120, 300, 320]) {
        try {
          await _notifications.cancel(id: base + i);
        } catch (_) {}
      }
    }
  }

  /// Mengecek apakah waktu saat ini cocok dengan peringatan pra-sholat maupun waktu sholat.
  /// Menggunakan jendela toleransi 120 detik (dengan deduplication harian) agar throttling browser tidak melewatkan adzan.
  Future<void> tryTriggerForegroundAdzan({
    required JadwalSholat jadwal,
    required Map<String, bool> enabledPrayers,
    required DateTime now,
  }) async {
    if (!masterReminderEnabled.value) return;

    for (final slot in jadwal.toSlots(now)) {
      if (!(enabledPrayers[slot.key] ?? false)) continue;

      // 1. Cek peringatan sebelum masuk waktu sholat.
      if (preWarningEnabled.value && preWarningMinutes.value > 0) {
        final preDt = slot.dateTime.subtract(
          Duration(minutes: preWarningMinutes.value),
        );
        final preDiffSec = now.difference(preDt).inSeconds;
        if (preDiffSec >= 0 && preDiffSec <= 120) {
          await _firePreWarning(
            slot: slot,
            lokasi: jadwal.lokasi,
            minutesBefore: preWarningMinutes.value,
            now: now,
            dateIso: jadwal.dateIso,
          );
        }
      }

      // 2. Cek waktu masuk sholat.
      final diffSec = now.difference(slot.dateTime).inSeconds;
      if (diffSec < 0 || diffSec > 120) continue;

      final minuteKey = '${jadwal.dateIso}_${slot.key}';
      if (_lastTriggeredMinuteKey == minuteKey) {
        return;
      }

      _lastTriggeredMinuteKey = minuteKey;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefLastTriggeredKey, minuteKey);

      latestAlert.value = AdzanAlertEvent(
        prayerName: slot.label,
        timeText: slot.timeText,
        location: jadwal.lokasi,
        triggeredAt: now,
      );

      if (!kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          nativeAlarmsReady.value) {
        return;
      }

      await playAdzan(prayerName: slot.label);
      await showInstantNotification(
        id: 200 + slot.notificationId,
        title: 'Telah Masuk Waktu ${slot.label}',
        body: '${jadwal.lokasi} (${slot.timeText}) • أَرِحْنَا بِالصَّلَاةِ',
      );
      return;
    }
  }

  Future<void> _firePreWarning({
    required PrayerTimeSlot slot,
    required String lokasi,
    required int minutesBefore,
    required DateTime now,
    required String dateIso,
  }) async {
    final preKey = 'pre_${dateIso}_${slot.key}';
    if (_lastPreTriggeredMinuteKey == preKey) return;

    _lastPreTriggeredMinuteKey = preKey;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefLastPreTriggeredKey, preKey);

    latestAlert.value = AdzanAlertEvent(
      prayerName: slot.label,
      timeText: slot.timeText,
      location: lokasi,
      triggeredAt: now,
      isPreWarning: true,
      minutesBefore: minutesBefore,
    );

    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        nativeAlarmsReady.value) {
      return;
    }

    await playPreWarning(prayerName: '${slot.label} ($minutesBefore mnt lagi)');
    await showInstantNotification(
      id: 400 + slot.notificationId,
      title: '$minutesBefore Menit Menuju ${slot.label}',
      body: '$lokasi (${slot.timeText}) • Persiapkan wudhu & sholat berjamaah.',
      isPreWarning: true,
    );
  }

  void dismissAlert() {
    latestAlert.value = null;
  }

  Future<bool> showInstantNotification({
    required int id,
    required String title,
    required String body,
    bool isPreWarning = false,
  }) async {
    await initialize();
    try {
      await _notifications.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: _buildNotificationDetails(
          isPreWarning: isPreWarning,
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Notifikasi sistem belum diizinkan atau tidak tersedia: $e');
      return false;
    }
  }

  /// Memutar suara adzan: hanya file kustom dari device atau audio online.
  Future<void> playAdzan({required String prayerName}) async {
    await initialize();
    _onAdzanStartedHook?.call();

    try {
      await _adzanPlayer.stop().timeout(const Duration(seconds: 2));
      await _adzanPlayer.setVolume(1.0).timeout(const Duration(seconds: 2));
    } catch (_) {}

    activeAdzanPrayer.value = prayerName;
    isAdzanPlaying.value = true;
    audioStatusNote.value = null;

    final custom = adzanSource.value == 'custom'
        ? customAdzanAudio.value
        : null;
    if (custom != null) {
      final playedCustom = await _playStoredAudio(custom);
      if (playedCustom) {
        audioStatusNote.value =
            'Memutar suara adzan dari perangkat ("${custom.fileName}").';
        return;
      }
    }

    if (adzanSource.value == 'online' || useOnlineAudio.value) {
      try {
        await _adzanPlayer
            .play(UrlSource(onlineAdzanUrl))
            .timeout(const Duration(seconds: 5));
        audioStatusNote.value = 'Memutar audio adzan online.';
        return;
      } catch (e) {
        debugPrint('Audio online gagal: $e');
      }
    }

    final presetAsset = bundledAdzanAssetPaths[adzanSource.value];
    if (presetAsset != null) {
      try {
        await _adzanPlayer
            .play(AssetSource(presetAsset))
            .timeout(const Duration(seconds: 3));
        audioStatusNote.value =
            'Memutar preset bawaan "${bundledAdzanPresets[adzanSource.value]}".';
        return;
      } catch (e) {
        debugPrint('Preset adzan gagal diputar: $e');
      }
    }

    await _fallbackToBuiltInAdzan();
  }

  /// Memutar suara peringatan sebelum masuk waktu sholat.
  Future<void> playPreWarning({required String prayerName}) async {
    await initialize();
    _onAdzanStartedHook?.call();

    try {
      await _adzanPlayer.stop().timeout(const Duration(seconds: 2));
      await _adzanPlayer.setVolume(1.0).timeout(const Duration(seconds: 2));
    } catch (_) {}

    activeAdzanPrayer.value = 'Pengingat $prayerName';
    isAdzanPlaying.value = true;

    final customPre = customPreWarningAudio.value;
    if (customPre != null) {
      final ok = await _playStoredAudio(customPre);
      if (ok) {
        audioStatusNote.value =
            'Memutar suara peringatan pra-sholat ("${customPre.fileName}").';
        return;
      }
    }

    try {
      await _adzanPlayer
          .play(AssetSource('audio/pre_warning.wav'))
          .timeout(const Duration(seconds: 3));
      audioStatusNote.value = 'Memutar nada peringatan Bib-Bib-Bib bawaan.';
      return;
    } catch (e) {
      debugPrint('Nada pre_warning.wav gagal diputar: $e');
    }

    isAdzanPlaying.value = false;
    activeAdzanPrayer.value = null;
    audioStatusNote.value = 'Gagal memutar suara peringatan.';
  }

  Future<bool> _playStoredAudio(StoredCustomAudio stored) async {
    try {
      if (!kIsWeb && stored.filePath != null && stored.filePath!.isNotEmpty) {
        await _adzanPlayer.play(DeviceFileSource(stored.filePath!));
        return true;
      }
      if (stored.bytes != null && stored.bytes!.isNotEmpty) {
        await _adzanPlayer.play(
          BytesSource(stored.bytes!, mimeType: stored.mimeType),
        );
        return true;
      }
    } catch (e) {
      debugPrint('Gagal memutar audio kustom "${stored.fileName}": $e');
    }
    return false;
  }

  Future<void> _fallbackToBuiltInAdzan() async {
    try {
      await _adzanPlayer.stop().timeout(const Duration(seconds: 2));
      await _adzanPlayer
          .play(AssetSource('audio/adzan_mekkah.mp3'))
          .timeout(const Duration(seconds: 3));
      audioStatusNote.value =
          'Menggunakan preset bawaan "Adzan Mekkah" sebagai cadangan.';
      return;
    } catch (_) {}

    try {
      await _adzanPlayer.stop().timeout(const Duration(seconds: 2));
      await _adzanPlayer
          .play(AssetSource('audio/pre_warning.wav'))
          .timeout(const Duration(seconds: 3));
      audioStatusNote.value = 'Memutar nada pengingat bawaan.';
      return;
    } catch (_) {}

    isAdzanPlaying.value = false;
    activeAdzanPrayer.value = null;
    audioStatusNote.value =
        'Audio diblokir browser. Tekan "Aktifkan Notifikasi & Suara Adzan".';
  }

  Future<void> stopAdzan() async {
    try {
      await _adzanPlayer.stop().timeout(const Duration(seconds: 2));
    } catch (_) {}
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _nativeAdzanChannel
            .invokeMethod<void>('stopAdzan')
            .timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
    isAdzanPlaying.value = false;
    activeAdzanPrayer.value = null;
  }

  Future<void> testAdzanDanNotifikasi() async {
    await requestPermissionsAndWarmupAudio();
    final now = DateTime.now();
    final hhmm =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    latestAlert.value = AdzanAlertEvent(
      prayerName: 'Uji Coba',
      timeText: hhmm,
      location: 'AdzanPro',
      triggeredAt: now,
    );
    await playAdzan(prayerName: 'Uji Coba');
    await showInstantNotification(
      id: 999,
      title: 'Uji Notifikasi AdzanPro',
      body: 'أَرِحْنَا بِالصَّلَاةِ • Notifikasi & suara adzan aktif.',
    );
  }

  Future<void> testPreWarning() async {
    await requestPermissionsAndWarmupAudio();
    final now = DateTime.now();
    final hhmm =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    latestAlert.value = AdzanAlertEvent(
      prayerName: 'Sholat Berikutnya',
      timeText: hhmm,
      location: 'AdzanPro',
      triggeredAt: now,
      isPreWarning: true,
      minutesBefore: preWarningMinutes.value,
    );
    await playPreWarning(
      prayerName: 'Sholat (${preWarningMinutes.value} mnt lagi)',
    );
    await showInstantNotification(
      id: 997,
      title: 'Uji Peringatan ${preWarningMinutes.value} Menit Sebelum Sholat',
      body: 'Persiapkan wudhu & sholat berjamaah • أَرِحْنَا بِالصَّلَاةِ',
      isPreWarning: true,
    );
  }

  Future<void> scheduleSimulationInFiveSeconds({required String lokasi}) async {
    await requestPermissionsAndWarmupAudio();
    _simulationTimer?.cancel();

    final triggerTime = DateTime.now().add(const Duration(seconds: 5));

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      await _nativeAdzanChannel.invokeMethod<void>('scheduleSimulation', {
        'triggerAtMillis': triggerTime.millisecondsSinceEpoch,
        'title': 'Simulasi Masuk Waktu Sholat — $lokasi',
        'body': 'أَرِحْنَا بِالصَّلَاةِ • Alarm native 5 detik berhasil dijadwalkan.',
        'audioPath': adzanSource.value == 'custom'
            ? customAdzanAudio.value?.filePath
            : 'preset:${bundledAdzanNativeIds[adzanSource.value] ?? 'adzan_mekkah'}',
      });
      return;
    }

    _simulationTimer = Timer(const Duration(seconds: 5), () async {
      final now = DateTime.now();
      final hhmm =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      latestAlert.value = AdzanAlertEvent(
        prayerName: 'Simulasi Sholat',
        timeText: hhmm,
        location: lokasi,
        triggeredAt: now,
      );
      await playAdzan(prayerName: 'Simulasi Sholat');
      if (kIsWeb || defaultTargetPlatform == TargetPlatform.linux) {
        await showInstantNotification(
          id: 998,
          title: 'Simulasi Masuk Waktu Sholat — $lokasi',
          body: 'أَرِحْنَا بِالصَّلَاةِ • Pengingat waktu sholat aktif.',
        );
      }
    });
  }
}
