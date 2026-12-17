import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/jadwal_sholat.dart';
import '../services/custom_audio_storage.dart';
import '../services/notifikasi_adzan_service.dart';
import '../utils/hijri_converter.dart';
import '../widgets/hadith_carousel.dart';
import '../widgets/iconic_mosque_logo.dart';
import '../widgets/islamic_pattern_painter.dart';

/// Tab 1: Jadwal Sholat harian, Live Countdown, Carousel Hadits,
/// serta pengaturan Notifikasi, Audio Perangkat (IndexedDB/Lokal), & Peringatan Pra-Sholat.
class JadwalTab extends StatelessWidget {
  const JadwalTab({
    super.key,
    required this.selectedKota,
    required this.jadwal,
    required this.isLoading,
    required this.errorMessage,
    required this.now,
    required this.enabledPrayers,
    required this.scheduledCount,
    required this.onRetry,
    required this.onPickCity,
    required this.onTogglePrayer,
    required this.onEnableNotificationsAndAudio,
    required this.onRescheduleRequested,
  });

  final KotaKabupaten? selectedKota;
  final JadwalSholat? jadwal;
  final bool isLoading;
  final String? errorMessage;
  final DateTime now;
  final Map<String, bool> enabledPrayers;
  final int scheduledCount;
  final VoidCallback onRetry;
  final VoidCallback onPickCity;
  final Future<void> Function(String key, bool value) onTogglePrayer;
  final Future<void> Function() onEnableNotificationsAndAudio;
  final Future<void> Function() onRescheduleRequested;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final adzanService = NotifikasiAdzanService.instance;

    if (isLoading && jadwal == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Mengambil jadwal sholat sesuai area Anda...'),
            ],
          ),
        ),
      );
    }

    if (errorMessage != null && jadwal == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_off_rounded,
                    size: 48,
                    color: theme.colorScheme.error,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Jadwal Sholat Belum Termuat',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    errorMessage!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Coba Lagi'),
                      ),
                      OutlinedButton.icon(
                        onPressed: onPickCity,
                        icon: const Icon(Icons.location_city_rounded),
                        label: const Text('Pilih Kota'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final currentJadwal = jadwal!;
    final nextInfo = currentJadwal.findNextPrayer(now);
    final slots = currentJadwal.toSlots(now);

    return RefreshIndicator(
      onRefresh: () async => onRetry(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _HeroCountdownCard(
            jadwal: currentJadwal,
            nextInfo: nextInfo,
            now: now,
            onPickCity: onPickCity,
          ),
          const SizedBox(height: 14),
          const HadithCarousel(),
          const SizedBox(height: 14),
          _NotificationAndAudioCard(
            adzanService: adzanService,
            lokasi: currentJadwal.lokasi,
            scheduledCount: scheduledCount,
            onEnableNotificationsAndAudio: onEnableNotificationsAndAudio,
            onRescheduleRequested: onRescheduleRequested,
          ),
          if (errorMessage != null) ...[
            const SizedBox(height: 12),
            MaterialBanner(
              content: Text(errorMessage!),
              leading: const Icon(Icons.warning_amber_rounded),
              actions: [
                TextButton(onPressed: onRetry, child: const Text('Muat Ulang')),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Text(
                'Jadwal Sholat Hari Ini',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                currentJadwal.tanggal,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...slots.map((slot) {
            final isNext =
                nextInfo != null &&
                !nextInfo.isTomorrow &&
                nextInfo.slot.key == slot.key;
            final isEnabled = enabledPrayers[slot.key] ?? false;

            return _PrayerSlotTile(
              slot: slot,
              isNext: isNext,
              isPassed: slot.dateTime.isBefore(now),
              isEnabled: isEnabled,
              onChanged: (val) => onTogglePrayer(slot.key, val),
            );
          }),
        ],
      ),
    );
  }
}

class _HeroCountdownCard extends StatelessWidget {
  const _HeroCountdownCard({
    required this.jadwal,
    required this.nextInfo,
    required this.now,
    required this.onPickCity,
  });

  final JadwalSholat jadwal;
  final NextPrayerInfo? nextInfo;
  final DateTime now;
  final VoidCallback onPickCity;

  @override
  Widget build(BuildContext context) {
    final countdownText = nextInfo != null
        ? HijriConverter.formatCountdown(nextInfo!.remaining)
        : '--:--:--';
    final hijri = HijriConverter.toHijri(now);
    final gregorian = HijriConverter.formatGregorianId(now);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF065F46)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x47064E3B),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: CustomPaint(
          painter: const IslamicPatternPainter(),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    InkWell(
                      onTap: onPickCity,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              size: 16,
                              color: Color(0xFFFBBF24),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                jadwal.lokasi,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.edit_location_alt_outlined,
                              size: 14,
                              color: Colors.white70,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        nextInfo?.isTomorrow == true ? 'Besok' : 'Berikutnya',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          gregorian,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        hijri.formatted,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          color: Color(0xFFFBBF24),
                          fontFamily: 'AmiriNaskh',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (nextInfo != null) ...[
                  Text(
                    'Menuju Waktu ${nextInfo!.slot.label} (${nextInfo!.slot.timeText})',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    countdownText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 42,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFFFBBF24).withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Row(
                    children: [
                      IconicMosqueLogo(size: 34, showBadgeBackground: false),
                      SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'يَا بِلَالُ أَرِحْنَا بِالصَّلَاةِ',
                              style: TextStyle(
                                fontFamily: 'AmiriNaskh',
                                color: Color(0xFFFBBF24),
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '"Wahai Bilal, istirahatkan kami dengan sholat."',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationAndAudioCard extends StatefulWidget {
  const _NotificationAndAudioCard({
    required this.adzanService,
    required this.lokasi,
    required this.scheduledCount,
    required this.onEnableNotificationsAndAudio,
    required this.onRescheduleRequested,
  });

  final NotifikasiAdzanService adzanService;
  final String lokasi;
  final int scheduledCount;
  final Future<void> Function() onEnableNotificationsAndAudio;
  final Future<void> Function() onRescheduleRequested;

  @override
  State<_NotificationAndAudioCard> createState() =>
      _NotificationAndAudioCardState();
}

class _NotificationAndAudioCardState extends State<_NotificationAndAudioCard> {
  bool _settingsExpanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final adzanService = widget.adzanService;
    final lokasi = widget.lokasi;
    final scheduledCount = widget.scheduledCount;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.notifications_active_rounded,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Alarm Sholat, Audio Adzan & Peringatan',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: _settingsExpanded
                      ? 'Tutup pengaturan audio'
                      : 'Pengaturan audio',
                  onPressed: () {
                    setState(() => _settingsExpanded = !_settingsExpanded);
                  },
                  icon: Icon(
                    _settingsExpanded
                        ? Icons.settings_rounded
                        : Icons.settings_outlined,
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: adzanService.notificationsReady,
                  builder: (_, ready, _) => Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(
                      ready ? Icons.check_circle : Icons.info_outline,
                      size: 16,
                      color: ready
                          ? const Color(0xFF047857)
                          : const Color(0xFFD97706),
                    ),
                    label: Text(
                      kIsWeb
                          ? '$scheduledCount Alarm Web'
                          : (ready
                                ? '$scheduledCount Alarm Aktif'
                                : 'Perlu Izin'),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: widget.onEnableNotificationsAndAudio,
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text('Aktifkan Notifikasi & Suara Adzan'),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: adzanService.isAdzanPlaying,
                  builder: (_, playing, _) {
                    if (playing) {
                      return FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: theme.colorScheme.errorContainer,
                          foregroundColor: theme.colorScheme.onErrorContainer,
                        ),
                        onPressed: adzanService.stopAdzan,
                        icon: const Icon(Icons.stop_circle_rounded),
                        label: const Text('Hentikan Adzan'),
                      );
                    }
                    return OutlinedButton.icon(
                      onPressed: adzanService.testAdzanDanNotifikasi,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Uji Adzan'),
                    );
                  },
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await adzanService.scheduleSimulationInFiveSeconds(
                      lokasi: lokasi,
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Simulasi dijadwalkan: notifikasi & adzan akan muncul dalam 5 detik.',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.timer_outlined),
                  label: const Text('Simulasi 5 Detik'),
                ),
              ],
            ),
            if (!kIsWeb)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    TextButton.icon(
                      onPressed: adzanService.openExactAlarmSettings,
                      icon: const Icon(Icons.alarm_rounded, size: 18),
                      label: const Text('Izin Alarm Tepat'),
                    ),
                    TextButton.icon(
                      onPressed: adzanService.openBatteryOptimizationSettings,
                      icon: const Icon(Icons.battery_alert_rounded, size: 18),
                      label: const Text('Izinkan Latar Belakang'),
                    ),
                  ],
                ),
              ),
            ValueListenableBuilder<String?>(
              valueListenable: adzanService.audioStatusNote,
              builder: (_, note, _) {
                if (note == null || note.isEmpty) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    note,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              },
            ),
            if (_settingsExpanded) ...[
              const Divider(height: 22),

              // Bagian 1: Pilih Suara Adzan Kustom dari Perangkat (IndexedDB / Lokal).
              Text(
                'Suara Adzan dari Perangkat',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              ValueListenableBuilder<StoredCustomAudio?>(
                valueListenable: adzanService.customAdzanAudio,
                builder: (_, custom, _) => Row(
                  children: [
                    Expanded(
                      child: Text(
                        custom != null
                            ? 'File aktif: ${custom.fileName} (${kIsWeb ? 'IndexedDB' : 'Perangkat'})'
                            : 'Belum ada file adzan kustom.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => adzanService.pickAndSaveCustomAudio(
                        isPreWarning: false,
                      ),
                      icon: const Icon(Icons.audio_file_rounded, size: 18),
                      label: Text(custom == null ? 'Pilih File' : 'Ganti'),
                    ),
                    if (custom != null) ...[
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'Hapus Audio Kustom',
                        onPressed: () =>
                            adzanService.clearCustomAudio(isPreWarning: false),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Daftar Suara Muadzin',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              ValueListenableBuilder<String>(
                valueListenable: adzanService.adzanSource,
                builder: (_, source, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final option in const [
                          ('custom', 'Suara Perangkat'),
                          ('online', 'Muadzin Online'),
                          ('preset_mekkah', 'Adzan Mekkah'),
                          ('preset_madinah', 'Adzan Madinah'),
                          ('preset_kurdi', 'Adzan Kurdi'),
                          ('preset_tarhim', 'Tarhim'),
                        ])
                          ChoiceChip(
                            selected: source == option.$1,
                            label: Text(option.$2),
                            avatar: Icon(
                              option.$1 == 'custom'
                                  ? Icons.library_music_rounded
                                  : option.$1 == 'online'
                                  ? Icons.cloud_rounded
                                  : Icons.record_voice_over_rounded,
                              size: 18,
                            ),
                            onSelected: (selected) async {
                              if (!selected) return;
                              await adzanService.setAdzanSource(option.$1);
                              await widget.onRescheduleRequested();
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      source == 'custom'
                          ? 'Gunakan file adzan yang dipilih dari perangkat.'
                          : source.startsWith('preset_')
                          ? 'Gunakan preset bawaan yang tersimpan langsung di aplikasi.'
                          : 'Stream audio saat aplikasi sedang aktif.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),

              const Divider(height: 22),

              // Bagian 2: Pengaturan Suara Peringatan Sebelum Masuk Waktu Sholat.
              ValueListenableBuilder<bool>(
                valueListenable: adzanService.preWarningEnabled,
                builder: (_, enabled, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: enabled,
                      onChanged: (val) async {
                        await adzanService.setPreWarningEnabled(val);
                        await widget.onRescheduleRequested();
                      },
                      title: const Text(
                        'Suara Peringatan Sebelum Masuk Waktu Sholat',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Mengingatkan persiapan wudhu & sholat berjamaah sebelum adzan.',
                      ),
                    ),
                    if (enabled) ...[
                      const SizedBox(height: 6),
                      ValueListenableBuilder<int>(
                        valueListenable: adzanService.preWarningMinutes,
                        builder: (_, selectedMin, _) => Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Ingatkan:',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            for (final mins in const [5, 10, 15, 20])
                              ChoiceChip(
                                label: Text('$mins mnt'),
                                selected: selectedMin == mins,
                                onSelected: (isSel) async {
                                  if (!isSel) return;
                                  await adzanService.setPreWarningMinutes(mins);
                                  await widget.onRescheduleRequested();
                                },
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      ValueListenableBuilder<StoredCustomAudio?>(
                        valueListenable: adzanService.customPreWarningAudio,
                        builder: (_, preCustom, _) => Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              preCustom != null
                                  ? 'Nada peringatan: ${preCustom.fileName}'
                                  : 'Nada peringatan: Bib-Bib-Bib Bawaan',
                              style: theme.textTheme.bodySmall,
                            ),
                            OutlinedButton.icon(
                              onPressed: () => adzanService
                                  .pickAndSaveCustomAudio(isPreWarning: true),
                              icon: const Icon(
                                Icons.upload_file_rounded,
                                size: 17,
                              ),
                              label: Text(
                                preCustom == null ? 'Pilih Suara' : 'Ganti',
                              ),
                            ),
                            if (preCustom != null)
                              IconButton(
                                tooltip: 'Reset ke Nada Bawaan',
                                onPressed: () => adzanService.clearCustomAudio(
                                  isPreWarning: true,
                                ),
                                icon: const Icon(Icons.delete_outline_rounded),
                              ),
                            TextButton.icon(
                              onPressed: adzanService.testPreWarning,
                              icon: const Icon(
                                Icons.notifications_none_rounded,
                                size: 18,
                              ),
                              label: const Text('Uji Peringatan'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            if (kIsWeb)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFD97706).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.language_rounded,
                      size: 18,
                      color: Color(0xFFD97706),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Mode Web: File audio perangkat disimpan di IndexedDB browser dan berbunyi selama tab terbuka. Untuk alarm saat aplikasi ditutup penuh, gunakan aplikasi Android.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PrayerSlotTile extends StatelessWidget {
  const _PrayerSlotTile({
    required this.slot,
    required this.isNext,
    required this.isPassed,
    required this.isEnabled,
    required this.onChanged,
  });

  final PrayerTimeSlot slot;
  final bool isNext;
  final bool isPassed;
  final bool isEnabled;
  final ValueChanged<bool> onChanged;

  IconData _iconForKey(String key) {
    switch (key) {
      case 'imsak':
        return Icons.nights_stay_outlined;
      case 'subuh':
        return Icons.wb_twilight_rounded;
      case 'terbit':
        return Icons.wb_sunny_outlined;
      case 'dhuha':
        return Icons.light_mode_rounded;
      case 'dzuhur':
        return Icons.wb_sunny_rounded;
      case 'ashar':
        return Icons.sunny_snowing;
      case 'maghrib':
        return Icons.nights_stay_rounded;
      case 'isya':
        return Icons.bedtime_rounded;
      default:
        return Icons.access_time_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final highlightColor = isNext
        ? theme.colorScheme.primary.withValues(alpha: 0.10)
        : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: highlightColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isNext
              ? const Color(0xFFD97706)
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
          width: isNext ? 1.6 : 1,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: isNext
              ? const Color(0xFFD97706)
              : theme.colorScheme.primary.withValues(alpha: 0.12),
          foregroundColor: isNext ? Colors.white : theme.colorScheme.primary,
          child: Icon(_iconForKey(slot.key), size: 20),
        ),
        title: Row(
          children: [
            Text(
              slot.label,
              style: TextStyle(
                fontWeight: isNext ? FontWeight.w800 : FontWeight.w600,
                color: isPassed && !isNext
                    ? theme.colorScheme.onSurfaceVariant
                    : null,
              ),
            ),
            if (isNext) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFD97706),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Berikutnya',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Text(
          slot.isWajib ? 'Sholat Wajib' : 'Waktu Sunnah / Penanda',
          style: theme.textTheme.bodySmall,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              slot.timeText,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: isNext ? theme.colorScheme.primary : null,
              ),
            ),
            const SizedBox(width: 8),
            Switch.adaptive(value: isEnabled, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
