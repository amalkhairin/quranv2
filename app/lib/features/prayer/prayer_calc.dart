import 'dart:math' as math;

/// Waktu sholat yang ditampilkan.
enum Prayer {
  imsak('Imsak', false),
  subuh('Subuh', true),
  terbit('Terbit', false),
  dzuhur('Dzuhur', true),
  ashar('Ashar', true),
  maghrib('Maghrib', true),
  isya('Isya', true);

  const Prayer(this.label, this.isFard);
  final String label;

  /// Sholat wajib (punya notifikasi adzan).
  final bool isFard;
}

class PrayerDay {
  const PrayerDay(this.date, this.times);
  final DateTime date;
  final Map<Prayer, DateTime> times;

  DateTime operator [](Prayer p) => times[p]!;
}

/// Jadwal sholat dengan kriteria Kemenag RI: Subuh 20°, Isya 18°, Ashar Syafi'i,
/// dan ihtiyat. Hasilnya diuji terhadap jadwal resmi Kemenag untuk Jakarta,
/// Makassar, Jayapura, dan Medan (selisih maksimal 1 menit).
///
/// Waktu dihitung dalam zona waktu perangkat pada tanggal tersebut, kecuali
/// [tzOffsetHours] diisi (dipakai di unit test). Jam pada DateTime hasilnya
/// adalah jam di zona waktu tersebut.
PrayerDay computePrayerDay(DateTime date, double lat, double lng, {double? tzOffsetHours}) {
  final day = DateTime(date.year, date.month, date.day);
  final tz = tzOffsetHours ?? day.timeZoneOffset.inMinutes / 60.0;
  final raw = _rawTimes(day.year, day.month, day.day, lat, lng, tz);

  DateTime at(double minutes) => day.add(Duration(minutes: minutes.toInt()));
  int ceilMin(double v) => (v - 1e-9).ceil();

  final subuh = ceilMin(raw.fajr + 2).toDouble();
  return PrayerDay(day, {
    Prayer.imsak: at(subuh - 10),
    Prayer.subuh: at(subuh),
    Prayer.terbit: at((raw.sunrise - 2.6).floorToDouble()),
    Prayer.dzuhur: at(ceilMin(raw.dhuhr + 3).toDouble()),
    Prayer.ashar: at(ceilMin(raw.asr + 2).toDouble()),
    Prayer.maghrib: at(ceilMin(raw.maghrib + 2.7).toDouble()),
    Prayer.isya: at(ceilMin(raw.isha + 2).toDouble()),
  });
}

class _Raw {
  const _Raw(this.fajr, this.sunrise, this.dhuhr, this.asr, this.maghrib, this.isha);
  // Semua dalam menit sejak tengah malam waktu lokal.
  final double fajr, sunrise, dhuhr, asr, maghrib, isha;
}

double _rad(double d) => d * math.pi / 180;
double _deg(double r) => r * 180 / math.pi;
double _sin(double d) => math.sin(_rad(d));
double _cos(double d) => math.cos(_rad(d));
double _tan(double d) => math.tan(_rad(d));
double _asin(double x) => _deg(math.asin(x.clamp(-1.0, 1.0)));
double _acos(double x) => _deg(math.acos(x.clamp(-1.0, 1.0)));
double _atan2(double y, double x) => _deg(math.atan2(y, x));
double _acot(double x) => _deg(math.atan(1 / x));

double _fix(double a, double b) {
  final r = a - b * (a / b).floorToDouble();
  return r < 0 ? r + b : r;
}

double _julian(int year, int month, int day) {
  var y = year;
  var m = month;
  if (m <= 2) {
    y -= 1;
    m += 12;
  }
  final a = (y / 100).floor();
  final b = 2 - a + (a / 4).floor();
  return (365.25 * (y + 4716)).floorToDouble() + (30.6001 * (m + 1)).floorToDouble() + day + b - 1524.5;
}

/// Deklinasi matahari dan equation of time untuk julian date [jd].
({double decl, double eqt}) _sunPosition(double jd) {
  final d = jd - 2451545.0;
  final g = _fix(357.529 + 0.98560028 * d, 360);
  final q = _fix(280.459 + 0.98564736 * d, 360);
  final l = _fix(q + 1.915 * _sin(g) + 0.020 * _sin(2 * g), 360);
  final e = 23.439 - 0.00000036 * d;
  final ra = _fix(_atan2(_cos(e) * _sin(l), _cos(l)) / 15, 24);
  return (decl: _asin(_sin(e) * _sin(l)), eqt: q / 15 - ra);
}

_Raw _rawTimes(int y, int m, int d, double lat, double lng, double tz) {
  final jd = _julian(y, m, d) - lng / (15 * 24);

  double midDay(double t) => _fix(12 - _sunPosition(jd + t).eqt, 24);

  double sunAngleTime(double angle, double t, {required bool ccw}) {
    final decl = _sunPosition(jd + t).decl;
    final noon = midDay(t);
    final tt = 1 / 15 * _acos((-_sin(angle) - _sin(decl) * _sin(lat)) / (_cos(decl) * _cos(lat)));
    return noon + (ccw ? -tt : tt);
  }

  double asrTime(double factor, double t) {
    final decl = _sunPosition(jd + t).decl;
    final angle = -_acot(factor + _tan((lat - decl).abs()));
    return sunAngleTime(angle, t, ccw: false);
  }

  double toMinutes(double hours) => (hours + tz - lng / 15) * 60;

  return _Raw(
    toMinutes(sunAngleTime(20, 5 / 24, ccw: true)),
    toMinutes(sunAngleTime(0.833, 6 / 24, ccw: true)),
    toMinutes(midDay(12 / 24)),
    toMinutes(asrTime(1, 13 / 24)),
    toMinutes(sunAngleTime(0.833, 18 / 24, ccw: false)),
    toMinutes(sunAngleTime(18, 18 / 24, ccw: false)),
  );
}

/// Arah kiblat dalam derajat dari utara searah jarum jam.
double qiblaBearing(double lat, double lng) {
  const kaabaLat = 21.422487;
  const kaabaLng = 39.826206;
  final phi1 = _rad(lat);
  final phi2 = _rad(kaabaLat);
  final dl = _rad(kaabaLng - lng);
  final y = math.sin(dl);
  final x = math.cos(phi1) * math.tan(phi2) - math.sin(phi1) * math.cos(dl);
  return _fix(_deg(math.atan2(y, x)), 360);
}

/// Lintasan langit yang ditampilkan di kartu jadwal sholat.
/// Siang: Terbit → Maghrib (matahari). Malam: Maghrib → Subuh (bulan).
class SkyArc {
  const SkyArc({required this.night, required this.start, required this.end, required this.startLabel, required this.endLabel, required this.markers});

  final bool night;

  /// Ujung kiri dan kanan lintasan.
  final DateTime start, end;
  final String startLabel, endLabel;

  /// Penanda di sepanjang lintasan (Dzuhur dan Ashar, atau Isya dan sepertiga malam).
  final List<(String, DateTime)> markers;

  /// Posisi [t] pada lintasan, 0 (kiri) sampai 1 (kanan).
  double fraction(DateTime t) {
    final total = end.difference(start).inSeconds;
    if (total <= 0) return 0;
    return (t.difference(start).inSeconds / total).clamp(0.0, 1.0);
  }

  /// Benda langit sedang berada di atas lintasan (bukan menunggu di ujung).
  bool isActive(DateTime t) => !t.isBefore(start) && !t.isAfter(end);
}

/// Lintasan untuk saat [now]:
/// - Subuh sampai Maghrib: siang, Terbit → Maghrib (sebelum terbit, matahari menunggu di kiri).
/// - Maghrib sampai Subuh: malam, Maghrib → Subuh esok hari (atau Maghrib kemarin → Subuh hari ini
///   kalau sudah lewat tengah malam), dengan penanda Isya dan awal sepertiga malam terakhir.
SkyArc skyArcAt(DateTime now, double lat, double lng, {double? tzOffsetHours}) {
  PrayerDay dayAt(int offset) => computePrayerDay(DateTime(now.year, now.month, now.day + offset), lat, lng, tzOffsetHours: tzOffsetHours);

  SkyArc nightArc(PrayerDay evening, PrayerDay morning) {
    final maghrib = evening[Prayer.maghrib], subuh = morning[Prayer.subuh];
    final lastThird = maghrib.add(Duration(seconds: (subuh.difference(maghrib).inSeconds * 2 / 3).round()));
    return SkyArc(
      night: true,
      start: maghrib,
      end: subuh,
      startLabel: 'Maghrib',
      endLabel: 'Subuh',
      markers: [('Isya', evening[Prayer.isya]), ('Sepertiga malam', lastThird)],
    );
  }

  final today = dayAt(0);
  if (!now.isBefore(today[Prayer.maghrib])) return nightArc(today, dayAt(1));
  if (now.isBefore(today[Prayer.subuh])) return nightArc(dayAt(-1), today);
  return SkyArc(
    night: false,
    start: today[Prayer.terbit],
    end: today[Prayer.maghrib],
    startLabel: 'Terbit',
    endLabel: 'Maghrib',
    markers: [('Dzuhur', today[Prayer.dzuhur]), ('Ashar', today[Prayer.ashar])],
  );
}

/// Sholat wajib berikutnya setelah [now], beserta sholat wajib sebelumnya.
class NextPrayer {
  const NextPrayer({required this.prayer, required this.time, required this.previousTime});
  final Prayer prayer;
  final DateTime time;
  final DateTime previousTime;
}

NextPrayer nextPrayer(DateTime now, double lat, double lng) {
  final events = <(Prayer, DateTime)>[];
  for (final offset in const [-1, 0, 1]) {
    final day = computePrayerDay(DateTime(now.year, now.month, now.day + offset), lat, lng);
    for (final p in Prayer.values) {
      if (p.isFard) events.add((p, day[p]));
    }
  }
  for (var i = 1; i < events.length; i++) {
    if (events[i].$2.isAfter(now)) {
      return NextPrayer(prayer: events[i].$1, time: events[i].$2, previousTime: events[i - 1].$2);
    }
  }
  final last = events.last;
  return NextPrayer(prayer: last.$1, time: last.$2, previousTime: events[events.length - 2].$2);
}
