import 'package:alquran/core/utils/dates.dart';
import 'package:alquran/features/prayer/prayer_calc.dart';
import 'package:alquran/features/settings/settings_store.dart';
import 'package:alquran/services/prayer_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const loc = SavedLocation(lat: -6.1754, lng: 106.8272, label: 'Jakarta');
  final now = DateTime(2026, 11, 16, 9, 30);
  final data = buildPrayerWidgetData(now: now, location: loc, hijriAdjust: 1);
  final days = (data['days']! as List).cast<Map<String, Object>>();

  List<int> timesOf(int d) => (days[d]['t']! as List).cast<int>();

  test('30 hari, nama dan urutan sholat benar', () {
    expect(data['location'], 'Jakarta');
    expect(data['names'], ['Subuh', 'Dzuhur', 'Ashar', 'Maghrib', 'Isya']);
    expect(days.length, kWidgetDays);
    for (var d = 0; d < days.length; d++) {
      expect(days[d]['day'], dayKey(DateTime(2026, 11, 16 + d)));
    }
  });

  test('jadwal sama persis dengan perhitungan aplikasi (sumber yang sama dengan adzan)', () {
    for (var d = 0; d < days.length; d++) {
      final day = computePrayerDay(DateTime(2026, 11, 16 + d), loc.lat, loc.lng);
      expect(timesOf(d), [for (final p in kWidgetPrayers) day[p].millisecondsSinceEpoch]);
      expect(days[d]['hijri'], toHijri(DateTime(2026, 11, 16 + d), adjustDays: 1).label);
    }
  });

  test('semua waktu naik terus, lintas hari', () {
    final all = [for (var d = 0; d < days.length; d++) ...timesOf(d)];
    for (var i = 1; i < all.length; i++) {
      expect(all[i], greaterThan(all[i - 1]));
    }
  });

  group('sholat berikutnya (aturan yang sama dengan widget Android)', () {
    DateTime at(int d, int i) => DateTime.fromMillisecondsSinceEpoch(timesOf(d)[i]);

    test('tepat di waktu Dzuhur: berikutnya Ashar, Subuh dan Dzuhur redup', () {
      final t = at(0, 1);
      final sn = widgetSnapshotAt(data, t)!;
      expect(sn.nextName, 'Ashar');
      expect(sn.nextTime, at(0, 2));
      expect([for (var i = 0; i < 5; i++) sn.passed(i, t)], [true, true, false, false, false]);
      expect(sn.hijri, days[0]['hijri']);
      expect(sn.location, 'Jakarta');
    });

    test('setelah Isya: Subuh esok hari, jadwal esok tampil tanpa yang redup', () {
      final t = at(0, 4).add(const Duration(minutes: 1));
      final sn = widgetSnapshotAt(data, t)!;
      expect(sn.nextName, 'Subuh');
      expect(sn.nextTime, at(1, 0));
      expect(sn.times, [for (var i = 0; i < 5; i++) at(1, i)]);
      expect([for (var i = 0; i < 5; i++) sn.passed(i, t)], everyElement(isFalse));
      // Tanggal Hijriah tetap hari ini sampai tengah malam.
      expect(sn.hijri, days[0]['hijri']);
    });

    test('lewat tengah malam sebelum Subuh: Subuh hari itu, Hijriah ikut berganti', () {
      final t = DateTime(2026, 11, 17, 1, 0);
      final sn = widgetSnapshotAt(data, t)!;
      expect(sn.nextName, 'Subuh');
      expect(sn.nextTime, at(1, 0));
      expect(sn.hijri, days[1]['hijri']);
    });

    test('jadwal habis (aplikasi tidak dibuka 30 hari): tidak ada sholat berikutnya', () {
      expect(widgetSnapshotAt(data, DateTime(2026, 12, 31)), isNull);
    });
  });
}
