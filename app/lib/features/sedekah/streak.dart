import '../../core/utils/dates.dart';

/// Ringkasan streak, dihitung ulang dari daftar tanggal check-in.
class StreakStats {
  const StreakStats({required this.current, required this.best, required this.total, required this.doneToday, required this.brokenYesterday});

  /// Hari berturut-turut sampai hari ini (atau sampai kemarin kalau hari ini belum check-in).
  final int current;
  final int best;
  final int total;
  final bool doneToday;

  /// Benar kalau pernah check-in tapi kemarin dan hari ini kosong, artinya streak terputus.
  final bool brokenYesterday;

  static const empty = StreakStats(current: 0, best: 0, total: 0, doneToday: false, brokenYesterday: false);
}

/// Hitung streak. Fungsi murni supaya mudah diuji.
StreakStats computeStreak(Iterable<DateTime> checkIns, DateTime today) {
  final days = checkIns.map(dayNumber).toSet();
  if (days.isEmpty) return StreakStats.empty;

  final t = dayNumber(today);
  final doneToday = days.contains(t);
  var cursor = doneToday ? t : t - 1;
  var current = 0;
  while (days.contains(cursor)) {
    current++;
    cursor--;
  }

  final sorted = days.toList()..sort();
  var best = 0;
  var run = 0;
  int? prev;
  for (final d in sorted) {
    run = (prev != null && d == prev + 1) ? run + 1 : 1;
    if (run > best) best = run;
    prev = d;
  }

  return StreakStats(current: current, best: best, total: days.length, doneToday: doneToday, brokenYesterday: current == 0);
}
