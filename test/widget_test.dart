import 'package:adzan_pro/main.dart';
import 'package:adzan_pro/models/jadwal_sholat.dart';
import 'package:adzan_pro/models/quran_model.dart';
import 'package:adzan_pro/utils/hijri_converter.dart';
import 'package:adzan_pro/widgets/hadith_carousel.dart';
import 'package:adzan_pro/widgets/qibla_dial_painter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('JadwalSholat parsing & countdown', () {
    test('parses direct jadwal map with lokasi/daerah', () {
      final json = {
        'status': true,
        'data': {
          'id': 'eda80a3d5b344bc40f3bc04f65b7a357',
          'lokasi': 'KOTA KEDIRI',
          'daerah': 'JAWA TIMUR',
          'jadwal': {
            'tanggal': 'Minggu, 06/12/2026',
            'imsak': '04:05',
            'subuh': '04:15',
            'terbit': '05:32',
            'dhuha': '06:00',
            'dzuhur': '11:44',
            'ashar': '15:08',
            'maghrib': '17:52',
            'isya': '19:06',
            'date': '2026-12-06',
          },
        },
      };

      final jadwal = JadwalSholat.fromApiResponse(
        json,
        targetDate: DateTime(2026, 12, 6),
      );

      expect(jadwal.lokasi, 'KOTA KEDIRI');
      expect(jadwal.subuh, '04:15');
      expect(jadwal.isya, '19:06');

      final next = jadwal.findNextPrayer(DateTime(2026, 12, 6, 12, 0));
      expect(next, isNotNull);
      expect(next!.slot.key, 'ashar');
      expect(next.isTomorrow, isFalse);

      final afterIsya = jadwal.findNextPrayer(DateTime(2026, 12, 6, 20, 0));
      expect(afterIsya, isNotNull);
      expect(afterIsya!.slot.key, 'subuh');
      expect(afterIsya.isTomorrow, isTrue);
    });

    test('parses date-keyed jadwal map with kabko/prov', () {
      final json = {
        'status': true,
        'data': {
          'id': 'abc123',
          'kabko': 'KOTA BANDUNG',
          'prov': 'JAWA BARAT',
          'jadwal': {
            '2026-12-06': {
              'tanggal': 'Minggu, 06/12/2026',
              'imsak': '04:01',
              'subuh': '04:11',
              'terbit': '05:29',
              'dhuha': '05:57',
              'dzuhur': '11:42',
              'ashar': '15:05',
              'maghrib': '17:56',
              'isya': '19:09',
            },
          },
        },
      };

      final jadwal = JadwalSholat.fromApiResponse(
        json,
        targetDate: DateTime(2026, 12, 6),
      );

      expect(jadwal.lokasi, 'KOTA BANDUNG');
      expect(jadwal.daerah, 'JAWA BARAT');
      expect(jadwal.maghrib, '17:56');
    });

    test('throws FormatException when API structure is invalid', () {
      expect(
        () => JadwalSholat.fromApiResponse(
          {'status': false, 'message': 'Data tidak ditemukan'},
          targetDate: DateTime(2026, 12, 6),
        ),
        throwsFormatException,
      );
    });
  });

  group('QiblaMath & HijriConverter', () {
    test('calculates accurate Qibla bearing for Jakarta (~295 deg)', () {
      final bearing = QiblaMath.calculateBearing(
        latitude: -6.175392,
        longitude: 106.827153,
      );
      expect(bearing, greaterThan(294.0));
      expect(bearing, lessThan(296.5));

      final distKm = QiblaMath.distanceToKaabaKm(
        latitude: -6.175392,
        longitude: 106.827153,
      );
      expect(distKm, greaterThan(7800));
      expect(distKm, lessThan(8100));
    });

    test('formats Hijri date and countdown cleanly', () {
      final hijri = HijriConverter.toHijri(DateTime(2026, 12, 6));
      expect(hijri.year, greaterThanOrEqualTo(1447));
      expect(hijri.formatted, contains('H'));

      expect(
        HijriConverter.formatCountdown(
          const Duration(hours: 1, minutes: 5, seconds: 9),
        ),
        '01:05:09',
      );
    });

    test('converts numbers to Arabic-Indic digits for Mushaf pages', () {
      expect(toArabicIndicDigits(1), '١');
      expect(toArabicIndicDigits(286), '٢٨٦');
      expect(MushafPage.totalPages, 604);
    });
  });

    test('HadithCarousel includes all 4 required prayer themes', () {
      final categories = HadithCarousel.items.map((e) => e.category).toSet();
      expect(categories, contains('Keutamaan Sholat'));
      expect(categories, contains('Sholat Berjamaah'));
      expect(categories, contains('Sholat di Awal Waktu'));
      expect(categories, contains('Sunnah Sebelum Sholat Wajib'));
    });

    testWidgets('AdzanProApp renders Arabic title and 3 primary tabs',
        (tester) async {
      SharedPreferences.setMockInitialValues({});

      await tester.pumpWidget(const AdzanProApp());
      await tester.pump();

      expect(find.text('أَرِحْنَا بِالصَّلَاةِ'), findsOneWidget);
      expect(find.text('Sholat'), findsOneWidget);
      expect(find.text('Kiblat'), findsOneWidget);
      expect(find.text("Al-Qur'an"), findsOneWidget);
    });
}
