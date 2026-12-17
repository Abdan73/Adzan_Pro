/// Model ringkasan surah dari API eQuran.id v2.
class SurahSummary {
  const SurahSummary({
    required this.nomor,
    required this.nama,
    required this.namaLatin,
    required this.jumlahAyat,
    required this.tempatTurun,
    required this.arti,
    required this.deskripsi,
    required this.audioFull,
  });

  final int nomor;
  final String nama;
  final String namaLatin;
  final int jumlahAyat;
  final String tempatTurun;
  final String arti;
  final String deskripsi;
  final Map<String, String> audioFull;

  factory SurahSummary.fromJson(Map<String, dynamic> json) {
    final rawAudio = json['audioFull'];
    final audioMap = <String, String>{};
    if (rawAudio is Map) {
      rawAudio.forEach((key, value) {
        if (value != null && value.toString().isNotEmpty) {
          audioMap[key.toString()] = value.toString();
        }
      });
    }

    return SurahSummary(
      nomor: (json['nomor'] as num?)?.toInt() ?? 0,
      nama: (json['nama'] ?? '').toString(),
      namaLatin: (json['namaLatin'] ?? '').toString(),
      jumlahAyat: (json['jumlahAyat'] as num?)?.toInt() ?? 0,
      tempatTurun: (json['tempatTurun'] ?? '').toString(),
      arti: (json['arti'] ?? '').toString(),
      deskripsi: (json['deskripsi'] ?? '').toString(),
      audioFull: audioMap,
    );
  }

  String? get preferredAudioUrl =>
      audioFull['05'] ??
      audioFull['01'] ??
      (audioFull.isNotEmpty ? audioFull.values.first : null);
}

/// Model satu ayat Al-Qur'an lengkap dengan Arab, Latin, terjemahan, dan audio.
class AyatItem {
  const AyatItem({
    required this.nomorAyat,
    required this.teksArab,
    required this.teksLatin,
    required this.teksIndonesia,
    required this.audio,
  });

  final int nomorAyat;
  final String teksArab;
  final String teksLatin;
  final String teksIndonesia;
  final Map<String, String> audio;

  factory AyatItem.fromJson(Map<String, dynamic> json) {
    final rawAudio = json['audio'];
    final audioMap = <String, String>{};
    if (rawAudio is Map) {
      rawAudio.forEach((key, value) {
        if (value != null && value.toString().isNotEmpty) {
          audioMap[key.toString()] = value.toString();
        }
      });
    }

    return AyatItem(
      nomorAyat: (json['nomorAyat'] as num?)?.toInt() ?? 0,
      teksArab: (json['teksArab'] ?? '').toString(),
      teksLatin: (json['teksLatin'] ?? '').toString(),
      teksIndonesia: (json['teksIndonesia'] ?? '').toString(),
      audio: audioMap,
    );
  }

  String? get preferredAudioUrl =>
      audio['05'] ??
      audio['01'] ??
      (audio.isNotEmpty ? audio.values.first : null);
}

/// Model detail surah beserta seluruh daftar ayatnya.
class SurahDetail {
  const SurahDetail({
    required this.summary,
    required this.ayat,
  });

  final SurahSummary summary;
  final List<AyatItem> ayat;

  factory SurahDetail.fromJson(Map<String, dynamic> json) {
    final summary = SurahSummary.fromJson(json);
    final rawAyat = json['ayat'];
    final ayatList = <AyatItem>[];
    if (rawAyat is List) {
      for (final item in rawAyat) {
        if (item is Map) {
          ayatList.add(AyatItem.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return SurahDetail(summary: summary, ayat: ayatList);
  }
}

/// Satu ayat pada halaman Mushaf Madani (604 halaman).
class MushafAyah {
  const MushafAyah({
    required this.surahNomor,
    required this.surahNamaArab,
    required this.surahNamaLatin,
    required this.nomorAyat,
    required this.juz,
    required this.teksArab,
    required this.terjemahanId,
  });

  final int surahNomor;
  final String surahNamaArab;
  final String surahNamaLatin;
  final int nomorAyat;
  final int juz;
  final String teksArab;
  final String terjemahanId;
}

/// Satu halaman penuh Mushaf (Halaman 1 s/d 604) persis susunan buku Al-Qur'an.
class MushafPage {
  const MushafPage({
    required this.pageNumber,
    required this.juz,
    required this.surahNames,
    required this.ayahs,
  });

  static const int totalPages = 604;

  final int pageNumber;
  final int juz;
  final List<String> surahNames;
  final List<MushafAyah> ayahs;
}

/// Mengubah angka Latin menjadi angka Arab-Indic (١٢٣...) untuk nomor ayat Mushaf.
String toArabicIndicDigits(int number) {
  const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  final str = number.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < str.length; i++) {
    final code = str.codeUnitAt(i) - 48;
    if (code >= 0 && code <= 9) {
      buffer.write(digits[code]);
    } else {
      buffer.write(str[i]);
    }
  }
  return buffer.toString();
}

/// Penanda terakhir baca Al-Qur'an yang disimpan di SharedPreferences.
class LastReadQuran {
  const LastReadQuran({
    required this.surahNomor,
    required this.surahNamaLatin,
    required this.surahNamaArab,
    required this.ayatNomor,
    required this.savedAtIso,
    this.mushafPage,
  });

  final int surahNomor;
  final String surahNamaLatin;
  final String surahNamaArab;
  final int ayatNomor;
  final String savedAtIso;
  final int? mushafPage;

  factory LastReadQuran.fromJson(Map<String, dynamic> json) {
    return LastReadQuran(
      surahNomor: (json['surahNomor'] as num?)?.toInt() ?? 1,
      surahNamaLatin: (json['surahNamaLatin'] ?? 'Al-Fatihah').toString(),
      surahNamaArab: (json['surahNamaArab'] ?? 'الفاتحة').toString(),
      ayatNomor: (json['ayatNomor'] as num?)?.toInt() ?? 1,
      savedAtIso: (json['savedAtIso'] ?? '').toString(),
      mushafPage: (json['mushafPage'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'surahNomor': surahNomor,
        'surahNamaLatin': surahNamaLatin,
        'surahNamaArab': surahNamaArab,
        'ayatNomor': ayatNomor,
        'savedAtIso': savedAtIso,
        if (mushafPage != null) 'mushafPage': mushafPage,
      };
}
