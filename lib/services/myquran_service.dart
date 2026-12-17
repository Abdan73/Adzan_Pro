import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/jadwal_sholat.dart';

/// Pengecualian khusus layanan API MyQuran v3.
class MyQuranException implements Exception {
  const MyQuranException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Layanan integrasi API MyQuran v3 (`https://api.myquran.com/v3/sholat`).
class MyQuranService {
  MyQuranService({http.Client? client}) : _client = client ?? http.Client();

  static const String baseUrl = 'https://api.myquran.com/v3/sholat';
  static const Duration _timeout = Duration(seconds: 12);
  static const String _cachePrefix = 'myquran_month_cache_v2_';

  final http.Client _client;
  final Map<String, Map<String, dynamic>> _memoryCache = {};

  /// Mencari kota/kabupaten berdasarkan kata kunci.
  /// Jika kata kunci kosong, mengambil daftar seluruh kota/kabupaten.
  Future<List<KotaKabupaten>> searchKota(String keyword) async {
    final trimmed = keyword.trim();
    final Uri uri = trimmed.isEmpty
        ? Uri.parse('$baseUrl/kabkota/all')
        : Uri.parse('$baseUrl/kabkota/cari/${Uri.encodeComponent(trimmed)}');

    try {
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) {
        throw MyQuranException(
          'Gagal mencari lokasi (HTTP ${response.statusCode}).',
        );
      }

      final dynamic decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const MyQuranException(
          'Format respons pencarian lokasi tidak valid.',
        );
      }

      if (decoded['status'] == false) {
        return const [];
      }

      final dynamic data = decoded['data'];
      if (data is! List) {
        throw const MyQuranException(
          'Daftar kota tidak ditemukan di respons API.',
        );
      }

      final results = <KotaKabupaten>[];
      for (final item in data) {
        if (item is Map) {
          try {
            results.add(
              KotaKabupaten.fromJson(Map<String, dynamic>.from(item)),
            );
          } catch (_) {
            // Lewati entri yang tidak valid agar hasil lain tetap tampil.
          }
        }
      }
      return results;
    } on TimeoutException {
      throw const MyQuranException(
        'Koneksi ke server MyQuran habis waktu. Periksa internet Anda.',
      );
    } on FormatException catch (e) {
      throw MyQuranException('Kesalahan format data lokasi: ${e.message}');
    } catch (e) {
      if (e is MyQuranException) rethrow;
      throw MyQuranException('Tidak dapat terhubung ke API MyQuran: $e');
    }
  }

  /// Mengambil kota bawaan (Jakarta) secara langsung dari API MyQuran v3.
  Future<KotaKabupaten> fetchDefaultJakarta() async {
    final list = await searchKota('jakarta');
    if (list.isEmpty) {
      throw const MyQuranException('Kota bawaan Jakarta tidak ditemukan.');
    }
    return list.firstWhere(
      (k) => k.lokasi.toUpperCase().contains('KOTA JAKARTA'),
      orElse: () => list.first,
    );
  }

  /// Mengambil jadwal sholat harian berdasarkan ID kota dan tanggal hari ini (`YYYY/MM/DD`),
  /// dengan fallback otomatis ke format `YYYY-MM-DD` dan `today` jika diperlukan.
  Future<JadwalSholat> getJadwalHarian({
    required KotaKabupaten kota,
    required DateTime date,
  }) async {
    final yyyy = date.year.toString().padLeft(4, '0');
    final mm = date.month.toString().padLeft(2, '0');
    final dd = date.day.toString().padLeft(2, '0');
    final isoDate = '$yyyy-$mm-$dd';

    final cached = await _readCachedResponse(kota, date, isoDate);
    if (cached != null) {
      return JadwalSholat.fromApiResponse(
        cached,
        targetDate: date,
        fallbackKotaId: kota.id,
        fallbackLokasi: kota.lokasi,
        fallbackDaerah: kota.daerah,
      );
    }

    final candidates = <Uri>[
      Uri.parse('$baseUrl/jadwal/${kota.id}/$yyyy-$mm-$dd?tz=Asia/Jakarta'),
      Uri.parse('$baseUrl/jadwal/${kota.id}/today?tz=Asia/Jakarta'),
      Uri.parse('$baseUrl/jadwal/${kota.id}/$yyyy/$mm/$dd'),
    ];

    String? lastError;

    for (final uri in candidates) {
      try {
        final response = await _client.get(uri).timeout(_timeout);
        if (response.statusCode != 200) {
          lastError = 'HTTP ${response.statusCode} pada ${uri.path}';
          continue;
        }

        final dynamic decoded = jsonDecode(response.body);
        if (decoded is! Map<String, dynamic>) {
          lastError = 'Respons bukan objek JSON.';
          continue;
        }

        final jadwal = JadwalSholat.fromApiResponse(
          decoded,
          targetDate: date,
          fallbackKotaId: kota.id,
          fallbackLokasi: kota.lokasi,
          fallbackDaerah: kota.daerah,
        );
        await _writeCachedResponse(kota, date, isoDate, decoded);
        return jadwal;
      } on TimeoutException {
        lastError = 'Permintaan ke $uri habis waktu.';
      } on FormatException catch (e) {
        lastError = e.message;
      } catch (e) {
        lastError = e.toString();
      }
    }

    throw MyQuranException(
      lastError ?? 'Gagal mengambil jadwal sholat dari API MyQuran v3.',
    );
  }

  Future<Map<String, dynamic>?> _readCachedResponse(
    KotaKabupaten kota,
    DateTime date,
    String isoDate,
  ) async {
    final key = _cacheKey(kota, date);
    var monthCache = _memoryCache[key];
    if (monthCache == null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString('$_cachePrefix$key');
        if (raw != null) {
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            monthCache = Map<String, dynamic>.from(decoded);
            _memoryCache[key] = monthCache;
          }
        }
      } catch (e) {
        // Cache rusak tidak boleh menggagalkan pengambilan jadwal.
        // API akan menjadi sumber utama untuk memperbaiki cache.
      }
    }

    final cached = monthCache?[isoDate];
    return cached is Map ? Map<String, dynamic>.from(cached) : null;
  }

  Future<void> _writeCachedResponse(
    KotaKabupaten kota,
    DateTime date,
    String isoDate,
    Map<String, dynamic> response,
  ) async {
    final key = _cacheKey(kota, date);
    final monthCache = _memoryCache[key] ?? <String, dynamic>{};
    monthCache[isoDate] = response;
    _memoryCache[key] = monthCache;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_cachePrefix$key', jsonEncode(monthCache));
  }

  String _cacheKey(KotaKabupaten kota, DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    return '${kota.id}_${date.year}-$month';
  }
}
