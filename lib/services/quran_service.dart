import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/quran_model.dart';

/// Pengecualian khusus layanan API Al-Qur'an.
class QuranApiException implements Exception {
  const QuranApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Layanan pengambilan 114 Surah (eQuran.id v2) dan Halaman Mushaf 1-604 (AlQuran.cloud).
class QuranService {
  QuranService({http.Client? client}) : _client = client ?? http.Client();

  static const String baseUrl = 'https://equran.id/api/v2/surat';
  static const String mushafBaseUrl = 'https://api.alquran.cloud/v1';
  static const Duration _timeout = Duration(seconds: 15);

  final http.Client _client;
  final Map<int, MushafPage> _mushafCache = {};

  Future<List<SurahSummary>> getDaftarSurah() async {
    try {
      final response = await _client.get(Uri.parse(baseUrl)).timeout(_timeout);
      if (response.statusCode != 200) {
        throw QuranApiException(
          'Gagal memuat daftar surah (HTTP ${response.statusCode}).',
        );
      }

      final dynamic decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> || decoded['data'] is! List) {
        throw const QuranApiException('Struktur respons daftar surah tidak valid.');
      }

      final rawList = decoded['data'] as List;
      return rawList
          .whereType<Map>()
          .map((item) => SurahSummary.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } on TimeoutException {
      throw const QuranApiException(
        'Koneksi ke server Al-Qur\'an habis waktu. Periksa internet Anda.',
      );
    } catch (e) {
      if (e is QuranApiException) rethrow;
      throw QuranApiException('Gagal memuat daftar surah: $e');
    }
  }

  Future<SurahDetail> getDetailSurah(int nomor) async {
    try {
      final response =
          await _client.get(Uri.parse('$baseUrl/$nomor')).timeout(_timeout);
      if (response.statusCode != 200) {
        throw QuranApiException(
          'Gagal memuat detail surah #$nomor (HTTP ${response.statusCode}).',
        );
      }

      final dynamic decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> || decoded['data'] is! Map) {
        throw const QuranApiException('Struktur respons detail surah tidak valid.');
      }

      return SurahDetail.fromJson(
        Map<String, dynamic>.from(decoded['data'] as Map),
      );
    } on TimeoutException {
      throw const QuranApiException(
        'Koneksi ke server Al-Qur\'an habis waktu saat memuat ayat.',
      );
    } catch (e) {
      if (e is QuranApiException) rethrow;
      throw QuranApiException('Gagal memuat ayat surah #$nomor: $e');
    }
  }

  /// Mengambil satu halaman Mushaf (1 - 604) beserta teks Arab Uthmani & terjemahan Indonesia.
  Future<MushafPage> getMushafPage(int pageNumber) async {
    final safePage = pageNumber.clamp(1, MushafPage.totalPages);
    final cached = _mushafCache[safePage];
    if (cached != null) return cached;

    try {
      final results = await Future.wait([
        _client
            .get(Uri.parse('$mushafBaseUrl/page/$safePage/quran-uthmani'))
            .timeout(_timeout),
        _client
            .get(Uri.parse('$mushafBaseUrl/page/$safePage/id.indonesian'))
            .timeout(_timeout),
      ]);

      final arRes = results[0];
      final idRes = results[1];

      if (arRes.statusCode != 200) {
        throw QuranApiException(
          'Gagal memuat halaman Mushaf #$safePage (HTTP ${arRes.statusCode}).',
        );
      }

      final arDecoded = jsonDecode(arRes.body) as Map<String, dynamic>;
      final arData = arDecoded['data'] as Map<String, dynamic>;
      final arAyahs = arData['ayahs'] as List;

      List<dynamic> idAyahs = const [];
      if (idRes.statusCode == 200) {
        final idDecoded = jsonDecode(idRes.body) as Map<String, dynamic>;
        final idData = idDecoded['data'] as Map<String, dynamic>?;
        idAyahs = (idData?['ayahs'] as List?) ?? const [];
      }

      final ayahs = <MushafAyah>[];
      final surahNames = <String>[];
      var juz = 1;

      for (var i = 0; i < arAyahs.length; i++) {
        final item = Map<String, dynamic>.from(arAyahs[i] as Map);
        final surah = Map<String, dynamic>.from(item['surah'] as Map);
        final surahNomor = (surah['number'] as num?)?.toInt() ?? 1;
        final surahArab = (surah['name'] ?? '').toString();
        final surahLatin = (surah['englishName'] ?? '').toString();
        final nomorAyat = (item['numberInSurah'] as num?)?.toInt() ?? 1;
        juz = (item['juz'] as num?)?.toInt() ?? juz;

        var teksArab = (item['text'] ?? '').toString().trim();
        // Di Mushaf Uthmani, ayat 1 (kecuali Al-Fatihah & At-Taubah) memuat basmalah di awal;
        // pisahkan basmalah agar header basmalah tampil rapi di atas awal surah.
        const basmalah = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';
        if (surahNomor != 1 &&
            surahNomor != 9 &&
            nomorAyat == 1 &&
            teksArab.startsWith(basmalah)) {
          teksArab = teksArab.substring(basmalah.length).trim();
        }

        if (!surahNames.contains(surahLatin) && surahLatin.isNotEmpty) {
          surahNames.add(surahLatin);
        }

        var terjemahan = '';
        if (i < idAyahs.length && idAyahs[i] is Map) {
          terjemahan = ((idAyahs[i] as Map)['text'] ?? '').toString().trim();
        }

        ayahs.add(
          MushafAyah(
            surahNomor: surahNomor,
            surahNamaArab: surahArab,
            surahNamaLatin: surahLatin,
            nomorAyat: nomorAyat,
            juz: juz,
            teksArab: teksArab,
            terjemahanId: terjemahan,
          ),
        );
      }

      final page = MushafPage(
        pageNumber: safePage,
        juz: juz,
        surahNames: surahNames,
        ayahs: ayahs,
      );
      _mushafCache[safePage] = page;
      return page;
    } on TimeoutException {
      throw const QuranApiException(
        'Koneksi ke server Mushaf habis waktu. Periksa internet Anda.',
      );
    } catch (e) {
      if (e is QuranApiException) rethrow;
      throw QuranApiException('Gagal memuat halaman Mushaf #$safePage: $e');
    }
  }

  /// Mengetahui nomor halaman Mushaf awal untuk suatu surah.
  Future<int> getSurahStartPage(int surahNomor) async {
    try {
      final response = await _client
          .get(Uri.parse('$mushafBaseUrl/ayah/$surahNomor:1/quran-uthmani'))
          .timeout(_timeout);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final data = decoded['data'] as Map<String, dynamic>?;
        final page = (data?['page'] as num?)?.toInt();
        if (page != null && page >= 1 && page <= MushafPage.totalPages) {
          return page;
        }
      }
    } catch (_) {}
    return 1;
  }
}
