/// Model data kota/kabupaten dari API MyQuran v3.
class KotaKabupaten {
  const KotaKabupaten({
    required this.id,
    required this.lokasi,
    required this.daerah,
  });

  final String id;
  final String lokasi;
  final String daerah;

  factory KotaKabupaten.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString().trim();
    final lokasi = (json['lokasi'] ?? json['kabko'] ?? json['nama'] ?? '')
        .toString()
        .trim();
    final daerah = (json['daerah'] ?? json['prov'] ?? json['provinsi'] ?? '')
        .toString()
        .trim();

    if (id.isEmpty || lokasi.isEmpty) {
      throw const FormatException('Data kota tidak lengkap dari API.');
    }

    return KotaKabupaten(
      id: id,
      lokasi: lokasi,
      daerah: daerah,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'lokasi': lokasi,
        'daerah': daerah,
      };

  String get displayName =>
      daerah.isEmpty ? lokasi : '$lokasi, $daerah';
}

/// Representasi satu slot waktu sholat/ibadah harian.
class PrayerTimeSlot {
  const PrayerTimeSlot({
    required this.key,
    required this.label,
    required this.timeText,
    required this.dateTime,
    required this.isWajib,
    required this.notificationId,
  });

  final String key;
  final String label;
  final String timeText;
  final DateTime dateTime;
  final bool isWajib;
  final int notificationId;
}

/// Informasi waktu sholat berikutnya beserta sisa durasi hitung mundur.
class NextPrayerInfo {
  const NextPrayerInfo({
    required this.slot,
    required this.remaining,
    required this.isTomorrow,
  });

  final PrayerTimeSlot slot;
  final Duration remaining;
  final bool isTomorrow;
}

/// Model jadwal sholat harian lengkap (Imsak hingga Isya).
class JadwalSholat {
  const JadwalSholat({
    required this.kotaId,
    required this.lokasi,
    required this.daerah,
    required this.tanggal,
    required this.dateIso,
    required this.imsak,
    required this.subuh,
    required this.terbit,
    required this.dhuha,
    required this.dzuhur,
    required this.ashar,
    required this.maghrib,
    required this.isya,
  });

  final String kotaId;
  final String lokasi;
  final String daerah;
  final String tanggal;
  final String dateIso;
  final String imsak;
  final String subuh;
  final String terbit;
  final String dhuha;
  final String dzuhur;
  final String ashar;
  final String maghrib;
  final String isya;

  static const List<String> orderedKeys = [
    'imsak',
    'subuh',
    'terbit',
    'dhuha',
    'dzuhur',
    'ashar',
    'maghrib',
    'isya',
  ];

  static const Map<String, String> labels = {
    'imsak': 'Imsak',
    'subuh': 'Subuh',
    'terbit': 'Terbit',
    'dhuha': 'Dhuha',
    'dzuhur': 'Dzuhur',
    'ashar': 'Ashar',
    'maghrib': 'Maghrib',
    'isya': 'Isya',
  };

  static const Map<String, bool> defaultToggleMap = {
    'imsak': false,
    'subuh': true,
    'terbit': false,
    'dhuha': false,
    'dzuhur': true,
    'ashar': true,
    'maghrib': true,
    'isya': true,
  };

  /// Mem-parsing berbagai variasi respons API MyQuran v3 secara aman.
  factory JadwalSholat.fromApiResponse(
    Map<String, dynamic> root, {
    required DateTime targetDate,
    String? fallbackKotaId,
    String? fallbackLokasi,
    String? fallbackDaerah,
  }) {
    if (root['status'] == false) {
      final msg = root['message']?.toString() ?? 'Permintaan jadwal gagal.';
      throw FormatException(msg);
    }

    final dynamic rawData = root['data'];
    final Map<String, dynamic> dataMap = rawData is Map<String, dynamic>
        ? rawData
        : (rawData is Map ? Map<String, dynamic>.from(rawData) : root);

    final kotaId = (dataMap['id'] ?? fallbackKotaId ?? '').toString().trim();
    final lokasi =
        (dataMap['lokasi'] ?? dataMap['kabko'] ?? fallbackLokasi ?? '')
            .toString()
            .trim();
    final daerah =
        (dataMap['daerah'] ?? dataMap['prov'] ?? fallbackDaerah ?? '')
            .toString()
            .trim();

    final yyyy = targetDate.year.toString().padLeft(4, '0');
    final mm = targetDate.month.toString().padLeft(2, '0');
    final dd = targetDate.day.toString().padLeft(2, '0');
    final isoKey = '$yyyy-$mm-$dd';

    final Map<String, dynamic> jadwalMap = _extractJadwalMap(dataMap, isoKey);

    final subuh = _sanitizeTime(jadwalMap['subuh']);
    final dzuhur = _sanitizeTime(jadwalMap['dzuhur']);
    final ashar = _sanitizeTime(jadwalMap['ashar']);
    final maghrib = _sanitizeTime(jadwalMap['maghrib']);
    final isya = _sanitizeTime(jadwalMap['isya']);

    if (subuh == null ||
        dzuhur == null ||
        ashar == null ||
        maghrib == null ||
        isya == null) {
      throw const FormatException(
        'Struktur jadwal sholat dari API tidak lengkap atau berubah.',
      );
    }

    return JadwalSholat(
      kotaId: kotaId,
      lokasi: lokasi.isEmpty ? 'Lokasi Terpilih' : lokasi,
      daerah: daerah,
      tanggal: (jadwalMap['tanggal'] ?? isoKey).toString(),
      dateIso: (jadwalMap['date'] ?? isoKey).toString(),
      imsak: _sanitizeTime(jadwalMap['imsak']) ?? _subtractTenMinutes(subuh),
      subuh: subuh,
      terbit: _sanitizeTime(jadwalMap['terbit']) ?? '--:--',
      dhuha: _sanitizeTime(jadwalMap['dhuha']) ?? '--:--',
      dzuhur: dzuhur,
      ashar: ashar,
      maghrib: maghrib,
      isya: isya,
    );
  }

  static Map<String, dynamic> _extractJadwalMap(
    Map<String, dynamic> dataMap,
    String isoKey,
  ) {
    final dynamic rawJadwal = dataMap['jadwal'] ?? dataMap;

    if (rawJadwal is Map) {
      final map = Map<String, dynamic>.from(rawJadwal);
      if (map.containsKey('subuh')) {
        return map;
      }
      if (map[isoKey] is Map) {
        return Map<String, dynamic>.from(map[isoKey] as Map);
      }
      for (final value in map.values) {
        if (value is Map && value.containsKey('subuh')) {
          return Map<String, dynamic>.from(value);
        }
      }
    } else if (rawJadwal is List && rawJadwal.isNotEmpty) {
      for (final item in rawJadwal) {
        if (item is Map) {
          final itemMap = Map<String, dynamic>.from(item);
          if (itemMap['date']?.toString() == isoKey) {
            return itemMap;
          }
        }
      }
      final first = rawJadwal.first;
      if (first is Map) {
        return Map<String, dynamic>.from(first);
      }
    }

    throw const FormatException('Objek jadwal tidak ditemukan pada respons.');
  }

  static String? _sanitizeTime(dynamic value) {
    if (value == null) return null;
    final raw = value.toString().trim();
    final match = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(raw);
    if (match == null) return null;
    final hour = int.tryParse(match.group(1)!);
    final minute = int.tryParse(match.group(2)!);
    if (hour == null || minute == null || hour > 23 || minute > 59) {
      return null;
    }
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  static String _subtractTenMinutes(String hhmm) {
    final parts = hhmm.split(':');
    final h = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    final dt = DateTime(2026, 1, 1, h, m).subtract(const Duration(minutes: 10));
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  String timeForKey(String key) {
    switch (key) {
      case 'imsak':
        return imsak;
      case 'subuh':
        return subuh;
      case 'terbit':
        return terbit;
      case 'dhuha':
        return dhuha;
      case 'dzuhur':
        return dzuhur;
      case 'ashar':
        return ashar;
      case 'maghrib':
        return maghrib;
      case 'isya':
        return isya;
      default:
        return '--:--';
    }
  }

  List<PrayerTimeSlot> toSlots(DateTime date) {
    final result = <PrayerTimeSlot>[];
    for (var i = 0; i < orderedKeys.length; i++) {
      final key = orderedKeys[i];
      final text = timeForKey(key);
      final parsed = _parseTimeOnDate(date, text);
      if (parsed == null) continue;
      result.add(
        PrayerTimeSlot(
          key: key,
          label: labels[key] ?? key,
          timeText: text,
          dateTime: parsed,
          isWajib: key == 'subuh' ||
              key == 'dzuhur' ||
              key == 'ashar' ||
              key == 'maghrib' ||
              key == 'isya',
          notificationId: 100 + i,
        ),
      );
    }
    return result;
  }

  NextPrayerInfo? findNextPrayer(DateTime now) {
    final todaySlots = toSlots(now);
    if (todaySlots.isEmpty) return null;

    for (final slot in todaySlots) {
      if (slot.dateTime.isAfter(now)) {
        return NextPrayerInfo(
          slot: slot,
          remaining: slot.dateTime.difference(now),
          isTomorrow: false,
        );
      }
    }

    // Jika semua waktu sholat hari ini sudah lewat, arahkan ke Subuh besok.
    final tomorrow = now.add(const Duration(days: 1));
    final subuhTomorrow = _parseTimeOnDate(tomorrow, subuh);
    if (subuhTomorrow == null) return null;
    final tomorrowSlot = PrayerTimeSlot(
      key: 'subuh',
      label: 'Subuh',
      timeText: subuh,
      dateTime: subuhTomorrow,
      isWajib: true,
      notificationId: 101,
    );
    return NextPrayerInfo(
      slot: tomorrowSlot,
      remaining: subuhTomorrow.difference(now),
      isTomorrow: true,
    );
  }

  static DateTime? _parseTimeOnDate(DateTime date, String hhmm) {
    final match = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(hhmm);
    if (match == null) return null;
    final h = int.parse(match.group(1)!);
    final m = int.parse(match.group(2)!);
    return DateTime(date.year, date.month, date.day, h, m);
  }
}
