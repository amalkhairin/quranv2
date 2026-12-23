import 'package:alquran/core/utils/dates.dart';
import 'package:alquran/features/prayer/prayer_calc.dart';
import 'package:flutter_test/flutter_test.dart';

/// Jadwal resmi Kemenag (bimasislam) dari api.myquran.com.
class _Case {
  const _Case(this.city, this.lat, this.lng, this.tz, this.date, this.expected);
  final String city;
  final double lat, lng, tz;
  final DateTime date;
  final Map<Prayer, String> expected;
}

Map<Prayer, String> _m(String imsak, String subuh, String terbit, String dzuhur, String ashar, String maghrib, String isya) => {
  Prayer.imsak: imsak,
  Prayer.subuh: subuh,
  Prayer.terbit: terbit,
  Prayer.dzuhur: dzuhur,
  Prayer.ashar: ashar,
  Prayer.maghrib: maghrib,
  Prayer.isya: isya,
};

int _minutes(String hm) => int.parse(hm.substring(0, 2)) * 60 + int.parse(hm.substring(3));

void main() {
  final cases = [
    _Case('Jakarta', -6.1754, 106.8272, 7, DateTime(2026, 11, 10), _m('03:56', '04:06', '05:22', '11:40', '14:59', '17:51', '19:03')),
    _Case('Jakarta', -6.1754, 106.8272, 7, DateTime(2026, 1, 1), _m('04:09', '04:19', '05:39', '12:00', '15:26', '18:14', '19:29')),
    _Case('Jakarta', -6.1754, 106.8272, 7, DateTime(2026, 6, 15), _m('04:29', '04:39', '05:57', '11:57', '15:18', '17:49', '19:04')),
    _Case('Makassar', -5.1477, 119.4327, 8, DateTime(2026, 11, 10), _m('04:08', '04:18', '05:33', '11:50', '15:09', '17:59', '19:11')),
    _Case('Makassar', -5.1477, 119.4327, 8, DateTime(2026, 3, 20), _m('04:42', '04:52', '06:03', '12:13', '15:21', '18:16', '19:25')),
    _Case('Jayapura', -2.5337, 140.7181, 9, DateTime(2026, 11, 10), _m('03:46', '03:56', '05:11', '11:25', '14:45', '17:31', '18:43')),
    _Case('Jayapura', -2.5337, 140.7181, 9, DateTime(2026, 3, 20), _m('04:17', '04:27', '05:38', '11:48', '14:52', '17:51', '18:59')),
    _Case('Medan', 3.5952, 98.6722, 7, DateTime(2026, 11, 10), _m('04:42', '04:52', '06:07', '12:13', '15:34', '18:11', '19:23')),
    _Case('Medan', 3.5952, 98.6722, 7, DateTime(2026, 3, 20), _m('05:05', '05:15', '06:26', '12:36', '15:42', '18:39', '19:47')),
  ];

  for (final c in cases) {
    test('${c.city} ${dayKey(c.date)} cocok dengan jadwal Kemenag (maks. 1 menit)', () {
      final day = computePrayerDay(c.date, c.lat, c.lng, tzOffsetHours: c.tz);
      for (final entry in c.expected.entries) {
        final got = day[entry.key];
        final gotMin = got.hour * 60 + got.minute;
        expect((gotMin - _minutes(entry.value)).abs(), lessThanOrEqualTo(1), reason: '${entry.key.label}: dapat ${formatTime(got)}, Kemenag ${entry.value}');
      }
    });
  }

  test('Jakarta 10 November 2026 persis sama', () {
    final day = computePrayerDay(DateTime(2026, 11, 10), -6.1754, 106.8272, tzOffsetHours: 7);
    expect(Prayer.values.map((p) => formatTime(day[p])).toList(), ['03:56', '04:06', '05:22', '11:40', '14:59', '17:51', '19:03']);
  });

  test('arah kiblat Jakarta sekitar 295 derajat', () {
    expect(qiblaBearing(-6.1754, 106.8272), closeTo(295.1, 0.5));
  });

  group('lintasan langit (siang/malam)', () {
    const lat = -6.1754, lng = 106.8272;
    SkyArc at(int d, int h, int m) => skyArcAt(DateTime(2026, 11, d, h, m), lat, lng, tzOffsetHours: 7);
    final day10 = computePrayerDay(DateTime(2026, 11, 10), lat, lng, tzOffsetHours: 7);
    final day11 = computePrayerDay(DateTime(2026, 11, 11), lat, lng, tzOffsetHours: 7);

    test('siang: Terbit → Maghrib dengan Dzuhur dan Ashar', () {
      final a = at(10, 12, 0);
      expect(a.night, isFalse);
      expect(a.start, day10[Prayer.terbit]);
      expect(a.end, day10[Prayer.maghrib]);
      expect(a.markers.map((m) => m.$1), ['Dzuhur', 'Ashar']);
      expect(a.isActive(DateTime(2026, 11, 10, 12)), isTrue);
      expect(a.fraction(DateTime(2026, 11, 10, 12)), inExclusiveRange(0, 1));
    });

    test('tepat Maghrib sampai sebelum tengah malam: malam, berakhir Subuh esok hari', () {
      for (final t in [day10[Prayer.maghrib], DateTime(2026, 11, 10, 20), DateTime(2026, 11, 10, 23, 59)]) {
        final a = at(10, t.hour, t.minute);
        expect(a.night, isTrue, reason: '$t');
        expect(a.start, day10[Prayer.maghrib]);
        expect(a.end, day11[Prayer.subuh]);
        expect(a.isActive(t), isTrue);
      }
      // Bulan bergerak maju, tidak diam di ujung.
      expect(at(10, 20, 0).fraction(DateTime(2026, 11, 10, 20)), lessThan(at(10, 23, 0).fraction(DateTime(2026, 11, 10, 23))));
      expect(at(10, 17, 51).fraction(day10[Prayer.maghrib]), 0);
    });

    test('lewat tengah malam: tetap lintasan malam yang sama (Maghrib kemarin → Subuh hari ini)', () {
      final a = at(11, 2, 30);
      expect(a.night, isTrue);
      expect(a.start, day10[Prayer.maghrib]);
      expect(a.end, day11[Prayer.subuh]);
      expect(a.fraction(DateTime(2026, 11, 11, 2, 30)), inExclusiveRange(0.7, 1));
    });

    test('penanda malam: Isya dan awal sepertiga malam terakhir', () {
      final a = at(10, 21, 0);
      expect(a.markers.map((m) => m.$1), ['Isya', 'Sepertiga malam']);
      expect(a.markers[0].$2, day10[Prayer.isya]);
      expect(a.fraction(a.markers[1].$2), closeTo(2 / 3, 0.001));
    });

    test('setelah Subuh sebelum Terbit: siang, matahari menunggu di ufuk kiri', () {
      final t = day11[Prayer.subuh].add(const Duration(minutes: 10));
      final a = at(11, t.hour, t.minute);
      expect(a.night, isFalse);
      expect(a.start, day11[Prayer.terbit]);
      expect(a.isActive(t), isFalse);
      expect(a.fraction(t), 0);
    });
  });

  test('urutan waktu sholat selalu naik', () {
    for (var m = 1; m <= 12; m++) {
      final day = computePrayerDay(DateTime(2026, m, 15), -6.1754, 106.8272, tzOffsetHours: 7);
      for (var i = 1; i < Prayer.values.length; i++) {
        expect(day[Prayer.values[i]].isAfter(day[Prayer.values[i - 1]]), isTrue);
      }
    }
  });
}
