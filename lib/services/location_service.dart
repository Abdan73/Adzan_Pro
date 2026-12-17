import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../models/jadwal_sholat.dart';
import 'myquran_service.dart';

enum LocationSourceType { gps, networkArea, defaultFallback, manual }

/// Hasil deteksi koordinat & nama area pengguna.
class DetectedLocation {
  const DetectedLocation({
    required this.latitude,
    required this.longitude,
    required this.source,
    this.cityName,
    this.statusNote,
  });

  final double latitude;
  final double longitude;
  final LocationSourceType source;
  final String? cityName;
  final String? statusNote;
}

/// Layanan deteksi GPS otomatis dengan fallback area IP/reverse-geocoding
/// untuk Kompas Kiblat dan penentuan kota default Jadwal Sholat.
class LocationService {
  LocationService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const Duration _httpTimeout = Duration(seconds: 8);

  /// Mendeteksi koordinat saat ini: prioritas GPS perangkat, lalu fallback geolokasi IP.
  Future<DetectedLocation> detectCoordinates({
    bool requestPermissionIfDenied = true,
  }) async {
    String? gpsNote;

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (serviceEnabled) {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied &&
            requestPermissionIfDenied) {
          permission = await Geolocator.requestPermission();
        }

        if (permission == LocationPermission.always ||
            permission == LocationPermission.whileInUse) {
          final pos = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.best,
              distanceFilter: 0,
              timeLimit: Duration(seconds: 15),
            ),
          );
          final cityName = await reverseGeocodeCity(
            pos.latitude,
            pos.longitude,
          );
          return DetectedLocation(
            latitude: pos.latitude,
            longitude: pos.longitude,
            source: LocationSourceType.gps,
            cityName: cityName,
          );
        } else {
          gpsNote = 'Izin GPS belum diberikan; memakai perkiraan area lokasi otomatis.';
        }
      } else {
        gpsNote = 'Layanan GPS nonaktif; memakai perkiraan area otomatis.';
      }
    } catch (_) {
      gpsNote =
          'GPS perangkat tidak tersedia; memakai perkiraan area otomatis.';
    }

    // Fallback berbasis IP area (berjalan di Web & Desktop tanpa GPS hardware).
    try {
      final res = await _client
          .get(
            Uri.parse(
              'https://api.bigdatacloud.net/data/reverse-geocode-client?localityLanguage=id',
            ),
          )
          .timeout(_httpTimeout);

      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final lat = (json['latitude'] as num?)?.toDouble();
        final lon = (json['longitude'] as num?)?.toDouble();
        final city = _extractCityCandidate(json);
        if (lat != null && lon != null && (lat != 0 || lon != 0)) {
          return DetectedLocation(
            latitude: lat,
            longitude: lon,
            source: LocationSourceType.networkArea,
            cityName: city,
            statusNote: gpsNote,
          );
        }
      }
    } catch (_) {}

    return DetectedLocation(
      latitude: -6.175392,
      longitude: 106.827153,
      source: LocationSourceType.defaultFallback,
      cityName: 'Jakarta',
      statusNote: gpsNote,
    );
  }

  /// Mengubah koordinat GPS menjadi nama kota/kabupaten.
  Future<String?> reverseGeocodeCity(double lat, double lon) async {
    try {
      final res = await _client
          .get(
            Uri.parse(
              'https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=$lat&longitude=$lon&localityLanguage=id',
            ),
          )
          .timeout(_httpTimeout);
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        return _extractCityCandidate(json);
      }
    } catch (_) {}
    return null;
  }

  /// Mencocokkan lokasi GPS/area pengguna dengan daftar kota di MyQuran v3.
  Future<KotaKabupaten?> detectMatchingMyQuranCity(
    MyQuranService myQuranService, {
    bool requestPermissionIfDenied = true,
  }) async {
    final loc = await detectCoordinates(
      requestPermissionIfDenied: requestPermissionIfDenied,
    );
    final rawCity = loc.cityName?.trim();
    if (rawCity == null || rawCity.isEmpty) {
      return null;
    }

    final candidates = _buildSearchKeywords(rawCity);
    for (final keyword in candidates) {
      try {
        final list = await myQuranService.searchKota(keyword);
        if (list.isNotEmpty) {
          return list.firstWhere(
            (k) => k.lokasi.toUpperCase().contains(
              'KOTA ${keyword.toUpperCase()}',
            ),
            orElse: () => list.first,
          );
        }
      } catch (_) {}
    }
    return null;
  }

  String? _extractCityCandidate(Map<String, dynamic> json) {
    final city = (json['city'] ?? '').toString().trim();
    if (city.isNotEmpty) return city;
    final locality = (json['locality'] ?? '').toString().trim();
    if (locality.isNotEmpty) return locality;
    final subdiv = (json['principalSubdivision'] ?? '').toString().trim();
    return subdiv.isNotEmpty ? subdiv : null;
  }

  List<String> _buildSearchKeywords(String rawCity) {
    final cleaned = rawCity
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
        )
        .trim();

    final result = <String>[];
    final noPrefix = rawCity
        .replaceAll(
          RegExp(r'^(Kota|Kabupaten|Kab\.?)\s+', caseSensitive: false),
          '',
        )
        .trim();
    if (noPrefix.isNotEmpty) result.add(noPrefix);
    if (cleaned.isNotEmpty && !result.contains(cleaned)) result.add(cleaned);
    if (rawCity.isNotEmpty && !result.contains(rawCity)) result.add(rawCity);
    return result;
  }
}
