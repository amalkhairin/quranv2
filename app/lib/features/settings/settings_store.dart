import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models.dart';
import '../prayer/prayer_calc.dart';

/// Lokasi untuk jadwal sholat.
class SavedLocation {
  const SavedLocation({required this.lat, required this.lng, required this.label});
  final double lat;
  final double lng;
  final String label;

  static const jakarta = SavedLocation(lat: -6.1754, lng: 106.8272, label: 'Jakarta');
}

class ReminderTime {
  const ReminderTime(this.hour, this.minute);
  final int hour;
  final int minute;

  String get label => '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  static ReminderTime parse(String? s, ReminderTime fallback) {
    if (s == null) return fallback;
    final p = s.split(':');
    if (p.length != 2) return fallback;
    final h = int.tryParse(p[0]);
    final m = int.tryParse(p[1]);
    if (h == null || m == null) return fallback;
    return ReminderTime(h, m);
  }
}

/// Semua pengaturan dan status kecil pengguna, disimpan di SharedPreferences.
class SettingsStore extends ChangeNotifier {
  SettingsStore(this._prefs);

  final SharedPreferences _prefs;

  static Future<SettingsStore> load() async => SettingsStore(await SharedPreferences.getInstance());

  // ---------- Tampilan ----------
  ThemeMode get themeMode => switch (_prefs.getString('theme')) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setString('theme', mode.name);
    notifyListeners();
  }

  bool get showLatin => _prefs.getBool('show_latin') ?? true;
  bool get showIndonesian => _prefs.getBool('show_id') ?? true;
  bool get showEnglish => _prefs.getBool('show_en') ?? false;
  Future<void> setShowLatin(bool v) => _setBool('show_latin', v);
  Future<void> setShowIndonesian(bool v) => _setBool('show_id', v);
  Future<void> setShowEnglish(bool v) => _setBool('show_en', v);

  /// Teks Arab berwarna tajwid (rasm Utsmani).
  bool get showTajweed => _prefs.getBool('show_tajweed') ?? false;
  Future<void> setShowTajweed(bool v) => _setBool('show_tajweed', v);

  double get arabicSize => _prefs.getDouble('arabic_size') ?? 26;
  double get textSize => _prefs.getDouble('text_size') ?? 14;
  Future<void> setArabicSize(double v) async {
    await _prefs.setDouble('arabic_size', v);
    notifyListeners();
  }

  Future<void> setTextSize(double v) async {
    await _prefs.setDouble('text_size', v);
    notifyListeners();
  }

  // ---------- Bacaan ----------
  LastRead? get lastRead {
    final s = _prefs.getInt('last_surah');
    final a = _prefs.getInt('last_ayah');
    if (s == null || a == null) return null;
    return LastRead(surah: s, ayah: a, alignment: _prefs.getDouble('last_align') ?? 0);
  }

  /// Simpan posisi terakhir dibaca. [alignment] adalah posisi tepi atas ayat
  /// di layar (0..1); hanya dipakai untuk mengembalikan tampilan yang sama.
  Future<void> setLastRead(int surah, int ayah, {double alignment = 0}) async {
    final align = (alignment.clamp(0.0, 0.95) * 100).roundToDouble() / 100;
    final current = lastRead;
    if (current != null && current.surah == surah && current.ayah == ayah) {
      if (current.alignment != align) await _prefs.setDouble('last_align', align);
      return;
    }
    await _prefs.setInt('last_surah', surah);
    await _prefs.setInt('last_ayah', ayah);
    await _prefs.setDouble('last_align', align);
    notifyListeners();
  }

  // ---------- Audio ----------
  String get qariId => _prefs.getString('qari') ?? '05';
  Future<void> setQariId(String id) async {
    await _prefs.setString('qari', id);
    notifyListeners();
  }

  // ---------- Sholat ----------
  SavedLocation get location {
    final lat = _prefs.getDouble('loc_lat');
    final lng = _prefs.getDouble('loc_lng');
    if (lat == null || lng == null) return SavedLocation.jakarta;
    return SavedLocation(lat: lat, lng: lng, label: _prefs.getString('loc_label') ?? 'Lokasi tersimpan');
  }

  bool get hasCustomLocation => _prefs.getDouble('loc_lat') != null;

  Future<void> setLocation(SavedLocation loc) async {
    await _prefs.setDouble('loc_lat', loc.lat);
    await _prefs.setDouble('loc_lng', loc.lng);
    await _prefs.setString('loc_label', loc.label);
    notifyListeners();
  }

  bool adzanEnabled(Prayer p) => _prefs.getBool('adzan_${p.name}') ?? p.isFard;
  Future<void> setAdzanEnabled(Prayer p, bool v) => _setBool('adzan_${p.name}', v);

  int get hijriAdjust => _prefs.getInt('hijri_adjust') ?? 0;
  Future<void> setHijriAdjust(int v) async {
    await _prefs.setInt('hijri_adjust', v.clamp(-2, 2));
    notifyListeners();
  }

  // ---------- Sedekah ----------
  bool get sedekahReminder => _prefs.getBool('sedekah_reminder') ?? true;
  Future<void> setSedekahReminder(bool v) => _setBool('sedekah_reminder', v);

  ReminderTime get reminderFirst => ReminderTime.parse(_prefs.getString('reminder_1'), const ReminderTime(20, 0));
  ReminderTime get reminderSecond => ReminderTime.parse(_prefs.getString('reminder_2'), const ReminderTime(21, 30));
  bool get reminderSecondEnabled => _prefs.getBool('reminder_2_on') ?? true;

  Future<void> setReminderFirst(ReminderTime t) async {
    await _prefs.setString('reminder_1', t.label);
    notifyListeners();
  }

  Future<void> setReminderSecond(ReminderTime t) async {
    await _prefs.setString('reminder_2', t.label);
    notifyListeners();
  }

  Future<void> setReminderSecondEnabled(bool v) => _setBool('reminder_2_on', v);

  // ---------- Lain-lain ----------
  bool get askedNotificationPermission => _prefs.getBool('asked_notif') ?? false;
  Future<void> setAskedNotificationPermission() => _prefs.setBool('asked_notif', true);

  /// Sudah pernah ditawari izin berjalan di latar belakang (optimasi baterai).
  bool get askedBackground => _prefs.getBool('asked_background') ?? false;
  Future<void> setAskedBackground() => _prefs.setBool('asked_background', true);

  /// Pengguna memilih "Nanti" pada saran optimasi baterai.
  bool get batteryHintDismissed => _prefs.getBool('battery_hint_dismissed') ?? false;
  Future<void> setBatteryHintDismissed() => _setBool('battery_hint_dismissed', true);

  Future<void> _setBool(String key, bool v) async {
    await _prefs.setBool(key, v);
    notifyListeners();
  }
}
