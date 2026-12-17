import 'dart:convert';

import 'package:adzan_pro/models/jadwal_sholat.dart';
import 'package:adzan_pro/services/myquran_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class _CountingClient extends http.BaseClient {
  int requestCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestCount++;
    final date = request.url.pathSegments.last;
    final body = jsonEncode({
      'status': true,
      'data': {
        'id': '1301',
        'lokasi': 'Kota Jakarta',
        'daerah': 'DKI Jakarta',
        'jadwal': {
          'tanggal': date,
          'date': date,
          'subuh': '04:30',
          'dzuhur': '12:00',
          'ashar': '15:20',
          'maghrib': '18:00',
          'isya': '19:10',
        },
      },
    });
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(body)),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const kota = KotaKabupaten(
    id: '1301',
    lokasi: 'Kota Jakarta',
    daerah: 'DKI Jakarta',
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('jadwal cache bulanan dipakai kembali tanpa panggilan API', () async {
    final client = _CountingClient();
    final date = DateTime(2026, 12, 17);

    await MyQuranService(client: client)
        .getJadwalHarian(kota: kota, date: date);
    await MyQuranService(client: client)
        .getJadwalHarian(kota: kota, date: date);

    expect(client.requestCount, 1);
  });

  test('bulan baru mengambil jadwal API lagi', () async {
    final client = _CountingClient();

    await MyQuranService(client: client)
        .getJadwalHarian(kota: kota, date: DateTime(2026, 12, 17));
    await MyQuranService(client: client)
        .getJadwalHarian(kota: kota, date: DateTime(2027, 1, 1));

    expect(client.requestCount, 2);
  });
}
