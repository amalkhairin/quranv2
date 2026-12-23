import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/utils/dates.dart';
import '../features/prayer/prayer_calc.dart';
import '../features/settings/settings_store.dart';

/// Sholat yang tampil di widget layar utama, berurutan.
const kWidgetPrayers = [Prayer.subuh, Prayer.dzuhur, Prayer.ashar, Prayer.maghrib, Prayer.isya];

/// Jumlah hari jadwal yang dikirim ke widget. Widget tetap benar selama ini
/// walau aplikasi tidak dibuka; setiap aplikasi dibuka, jadwal diperpanjang.
const kWidgetDays = 30;

/// Data jadwal untuk widget. Semua perhitungan dilakukan di sini (satu sumber
/// dengan aplikasi); widget Android hanya memilih sholat berikutnya dari daftar ini.
///
/// Format: `{v, location, names[5], days: [{day: 'yyyy-MM-dd', hijri, t: [ms x5]}]}`.
Map<String, Object> buildPrayerWidgetData({
  required DateTime now,
  required SavedLocation location,
  required int hijriAdjust,
  int days = kWidgetDays,
}) {
  return {
    'v': 1,
    'location': location.label,
    'names': [for (final p in kWidgetPrayers) p.label],
    'days': [
      for (var d = 0; d < days; d++)
        () {
          final date = DateTime(now.year, now.month, now.day + d);
          final day = computePrayerDay(date, location.lat, location.lng);
          return {
            'day': dayKey(date),
            'hijri': toHijri(date, adjustDays: hijriAdjust).label,
            't': [for (final p in kWidgetPrayers) day[p].millisecondsSinceEpoch],
          };
        }(),
    ],
  };
}

/// Apa yang ditampilkan widget pada saat [now]: sholat berikutnya dan jadwal hari
/// sholat itu. Aturan pemilihannya sama persis dengan widget Android
/// (`PrayerWidgetProvider.next`), jadi pratinjau di aplikasi selalu sama dengan widget.
class WidgetSnapshot {
  const WidgetSnapshot({required this.names, required this.times, required this.nextIndex, required this.location, required this.hijri});
  final List<String> names;

  /// Jadwal 5 sholat pada hari sholat berikutnya.
  final List<DateTime> times;
  final int nextIndex;
  final String location;

  /// Tanggal Hijriah hari ini ('' kalau tidak ada).
  final String hijri;

  DateTime get nextTime => times[nextIndex];
  String get nextName => names[nextIndex];

  /// Sudah lewat (ditampilkan redup): sebelum sholat berikutnya pada hari yang sama.
  bool passed(int i, DateTime now) => !times[i].isAfter(now);
}

WidgetSnapshot? widgetSnapshotAt(Map<String, Object> data, DateTime now) {
  final names = (data['names']! as List).cast<String>();
  final days = (data['days']! as List).cast<Map<String, Object>>();
  final ms = now.millisecondsSinceEpoch;
  final todayKey = dayKey(now);
  final hijri = days.where((d) => d['day'] == todayKey).map((d) => d['hijri']! as String).firstOrNull ?? '';
  for (final d in days) {
    final t = (d['t']! as List).cast<int>();
    for (var i = 0; i < t.length; i++) {
      if (t[i] > ms) {
        return WidgetSnapshot(
          names: names,
          times: [for (final v in t) DateTime.fromMillisecondsSinceEpoch(v)],
          nextIndex: i,
          location: data['location']! as String,
          hijri: hijri,
        );
      }
    }
  }
  return null;
}

/// Jembatan ke widget Android (lewat kanal sistem aplikasi).
class PrayerWidget {
  PrayerWidget._();

  static const _channel = MethodChannel('alquran/system');

  /// Kirim jadwal terbaru ke widget dan gambar ulang widget yang terpasang.
  static Future<void> sync(SettingsStore settings, {DateTime? now}) async {
    try {
      final data = buildPrayerWidgetData(now: now ?? DateTime.now(), location: settings.location, hijriAdjust: settings.hijriAdjust);
      await _channel.invokeMethod<void>('updatePrayerWidget', jsonEncode(data));
    } on MissingPluginException {
      // Test atau platform tanpa widget.
    } catch (e) {
      debugPrint('Widget jadwal gagal diperbarui: $e');
    }
  }

  /// Launcher mendukung "tambah widget" langsung dari aplikasi (Android 8+).
  static Future<bool> canPin() async {
    try {
      return await _channel.invokeMethod<bool>('canPinPrayerWidget') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Minta launcher menambahkan widget. Mengembalikan false kalau tidak didukung.
  static Future<bool> requestPin() async {
    try {
      return await _channel.invokeMethod<bool>('pinPrayerWidget') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Tab yang diminta saat aplikasi dibuka dari widget ('prayer'), diambil sekali.
  static Future<String?> takeLaunchTab() async {
    try {
      return await _channel.invokeMethod<String>('takeLaunchTab');
    } catch (_) {
      return null;
    }
  }

  /// Dipanggil kalau widget diketuk saat aplikasi sudah terbuka. Null untuk melepas.
  static void setOpenTabHandler(void Function(String tab)? onTab) {
    _channel.setMethodCallHandler(onTab == null
        ? null
        : (call) async {
            if (call.method != 'openTab') throw MissingPluginException();
            onTab(call.arguments as String);
            return null;
          });
  }

  /// Berapa widget jadwal yang sedang terpasang di layar utama.
  static Future<int> installedCount() async {
    try {
      return await _channel.invokeMethod<int>('prayerWidgetCount') ?? 0;
    } catch (_) {
      return 0;
    }
  }
}
