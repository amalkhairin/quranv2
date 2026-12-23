import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/utils/dates.dart';
import '../../data/user_database.dart';
import 'messages.dart';
import 'streak.dart';

class CheckInResult {
  const CheckInResult({required this.stats, required this.alreadyDone, this.milestone});
  final StreakStats stats;
  final bool alreadyDone;

  /// Milestone yang baru tercapai dan belum pernah dirayakan.
  final Milestone? milestone;
}

/// Check-in sedekah harian. Disimpan di user.db, terpisah dari data Al-Quran
/// supaya tidak terhapus saat data Al-Quran diimpor ulang.
class SedekahStore extends ChangeNotifier {
  SedekahStore._(this._db);

  final Database _db;
  final Set<String> _days = {};
  final Set<int> _celebrated = {};
  StreakStats _stats = StreakStats.empty;
  DateTime _computedFor = DateTime(2000);

  /// Dipanggil setelah check-in, misalnya untuk menjadwal ulang pengingat.
  VoidCallback? onChanged;

  static Future<SedekahStore> open() async {
    final store = SedekahStore._(await openUserDatabase());
    await store._load();
    return store;
  }

  Future<void> _load() async {
    _days
      ..clear()
      ..addAll((await _db.query('sedekah_checkin')).map((r) => r['tanggal'] as String));
    _celebrated
      ..clear()
      ..addAll((await _db.query('sedekah_milestone')).map((r) => r['hari'] as int));
    _recompute(DateTime.now());
  }

  void _recompute(DateTime now) {
    _stats = computeStreak(_days.map(parseDayKey), now);
    _computedFor = dateOnly(now);
  }

  /// Statistik untuk hari ini. Dihitung ulang kalau tanggal sudah berganti.
  StreakStats get stats {
    final now = DateTime.now();
    if (dateOnly(now) != _computedFor) _recompute(now);
    return _stats;
  }

  bool isChecked(DateTime day) => _days.contains(dayKey(day));

  Future<CheckInResult> checkIn() async {
    final now = DateTime.now();
    final key = dayKey(now);
    if (_days.contains(key)) {
      return CheckInResult(stats: stats, alreadyDone: true);
    }
    await _db.insert('sedekah_checkin', {'tanggal': key, 'dibuat_pada': now.millisecondsSinceEpoch}, conflictAlgorithm: ConflictAlgorithm.ignore);
    _days.add(key);
    _recompute(now);

    Milestone? reached;
    final m = milestoneFor(_stats.current);
    if (m != null && !_celebrated.contains(m.days)) {
      await _db.insert('sedekah_milestone', {'hari': m.days, 'dirayakan_pada': now.millisecondsSinceEpoch}, conflictAlgorithm: ConflictAlgorithm.ignore);
      _celebrated.add(m.days);
      reached = m;
    }
    notifyListeners();
    onChanged?.call();
    return CheckInResult(stats: _stats, alreadyDone: false, milestone: reached);
  }

  /// Dipanggil saat aplikasi kembali dibuka, supaya tampilan ikut berganti hari.
  void refreshDay() {
    final now = DateTime.now();
    if (dateOnly(now) != _computedFor) {
      _recompute(now);
      notifyListeners();
    }
  }
}
