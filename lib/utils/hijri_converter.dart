/// Utilitas konversi tanggal Masehi ke Hijriah (algoritma tabular Kuwaiti)
/// serta pemformatan tanggal berbahasa Indonesia tanpa dependensi tambahan.
class HijriDate {
  const HijriDate({
    required this.day,
    required this.month,
    required this.year,
    required this.monthName,
  });

  final int day;
  final int month;
  final int year;
  final String monthName;

  String get formatted => '$day $monthName $year H';
}

class HijriConverter {
  static const List<String> _hijriMonths = [
    'Muharram',
    'Safar',
    'Rabiul Awal',
    'Rabiul Akhir',
    'Jumadil Awal',
    'Jumadil Akhir',
    'Rajab',
    "Sya'ban",
    'Ramadhan',
    'Syawal',
    "Dzulqa'dah",
    'Dzulhijjah',
  ];

  static const List<String> _gregorianDays = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const List<String> _gregorianMonths = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  /// Mengonversi tanggal Masehi menjadi tanggal Hijriah.
  static HijriDate toHijri(DateTime date) {
    final day = date.day;
    var month = date.month;
    var year = date.year;

    if (month < 3) {
      year -= 1;
      month += 12;
    }

    final a = (year / 100).floor();
    var b = 2 - a + (a / 4).floor();

    if (year < 1583) b = 0;
    if (year == 1582) {
      if (month > 10) b = -10;
      if (month == 10) {
        b = 0;
        if (day > 4) b = -10;
      }
    }

    final jd = (365.25 * (year + 4716)).floor() +
        (30.6001 * (month + 1)).floor() +
        day +
        b -
        1524;

    const iYear = 10631.0 / 30.0;
    const epochAstro = 1948084.0;
    const shift1 = 8.01 / 60.0;

    var z = jd - epochAstro;
    final cyc = (z / 10631.0).floor();
    z = z - 10631.0 * cyc;
    final j = ((z - shift1) / iYear).floor();
    final iy = 30 * cyc + j;
    z = z - (j * iYear + shift1).floor();
    var im = ((z + 28.5001) / 29.5).floor();
    if (im == 13) im = 12;
    final id = z - (29.5001 * im - 29).floor();

    final hDay = id.toInt().clamp(1, 30);
    final hMonth = im.clamp(1, 12);
    final hYear = iy.toInt();

    return HijriDate(
      day: hDay,
      month: hMonth,
      year: hYear,
      monthName: _hijriMonths[hMonth - 1],
    );
  }

  /// Format tanggal Masehi: contoh "Minggu, 06 Desember 2026".
  static String formatGregorianId(DateTime date) {
    final dayName = _gregorianDays[date.weekday - 1];
    final monthName = _gregorianMonths[date.month - 1];
    final dd = date.day.toString().padLeft(2, '0');
    return '$dayName, $dd $monthName ${date.year}';
  }

  /// Format durasi hitung mundur menjadi "JJ:MM:DD".
  static String formatCountdown(Duration d) {
    final totalSeconds = d.inSeconds < 0 ? 0 : d.inSeconds;
    final hours = (totalSeconds ~/ 3600).toString().padLeft(2, '0');
    final minutes = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }
}
