import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/common.dart';
import '../../services/app_services.dart';
import '../more/reliability.dart';
import '../settings/settings_store.dart';
import 'cities.dart';
import 'prayer_calc.dart';
import 'prayer_widgets.dart';

class PrayerTab extends StatefulWidget {
  const PrayerTab({super.key, required this.bottomSpace});
  final double bottomSpace;

  @override
  State<PrayerTab> createState() => _PrayerTabState();
}

class _PrayerTabState extends State<PrayerTab> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final settings = context.watch<SettingsStore>();
    final loc = settings.location;
    final now = DateTime.now();
    final today = computePrayerDay(now, loc.lat, loc.lng);
    final next = nextPrayer(now, loc.lat, loc.lng);
    final hijri = toHijri(now, adjustDays: settings.hijriAdjust);
    final bearing = qiblaBearing(loc.lat, loc.lng);

    return ListView(
      padding: EdgeInsets.fromLTRB(18, MediaQuery.paddingOf(context).top + 10, 18, widget.bottomSpace),
      children: [
        const Text('Jadwal Sholat', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        InkWell(
          onTap: () => showLocationPicker(context),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Icon(Icons.place_outlined, size: 15, color: c.muted),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(loc.label, style: TextStyle(fontSize: 12.5, color: c.muted)),
                ),
                const SizedBox(width: 6),
                Text(
                  'Ubah',
                  style: TextStyle(fontSize: 12.5, color: c.primary, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
        Text('${formatDateLong(now)} · ${hijri.label}', style: TextStyle(fontSize: 12.5, color: c.muted)),
        const SizedBox(height: 14),
        SurfaceCard(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 300 / 152,
                child: CustomPaint(
                  painter: SkyArcPainter(
                    arc: skyArcAt(now, loc.lat, loc.lng),
                    now: now,
                    line: c.line,
                    done: c.primary,
                    sun: c.accent,
                    surface: c.surface,
                    muted: c.muted,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Menuju', style: TextStyle(fontSize: 11.5, color: c.muted)),
                        Text('${next.prayer.label} · ${formatTime(next.time)}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                  Text(
                    formatCountdown(next.time.difference(now)),
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: c.primary, fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                ],
              ),
            ],
          ),
        ),
        const NotificationHealthBanner(),
        const SizedBox(height: 14),
        for (var i = 0; i < Prayer.values.length; i++)
          _TimelineRow(
            prayer: Prayer.values[i],
            time: today[Prayer.values[i]],
            first: i == 0,
            last: i == Prayer.values.length - 1,
            isNext: next.prayer == Prayer.values[i] && dateOnly(next.time) == dateOnly(now),
            passed: !today[Prayer.values[i]].isAfter(now),
          ),
        const SizedBox(height: 14),
        SurfaceCard(
          child: Row(
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: CustomPaint(
                  painter: QiblaPainter(bearing: bearing, ring: c.line, needle: c.accent, ink: c.ink),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Arah kiblat ${bearing.toStringAsFixed(0)}°', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    Text(
                      'Dari arah utara searah jarum jam, untuk ${loc.label}. Gunakan kompas untuk mencocokkan arah utara.',
                      style: TextStyle(fontSize: 11.5, color: c.muted, height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SurfaceCard(
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MonthlySchedulePage())),
          child: Row(
            children: [
              Icon(Icons.calendar_month_rounded, color: c.primary),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('Jadwal sebulan', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              Icon(Icons.chevron_right_rounded, color: c.muted),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Metode Kemenag RI: Subuh 20°, Isya 18°, Ashar mazhab Syafi\'i, dengan ihtiyat. Imsak 10 menit sebelum Subuh.',
          style: TextStyle(fontSize: 11.5, color: c.muted, height: 1.5),
        ),
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.prayer, required this.time, required this.first, required this.last, required this.isNext, required this.passed});
  final Prayer prayer;
  final DateTime time;
  final bool first;
  final bool last;
  final bool isNext;
  final bool passed;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final settings = context.watch<SettingsStore>();
    final muted = passed && !isNext;
    final enabled = settings.adzanEnabled(prayer);
    return Container(
      decoration: BoxDecoration(color: isNext ? c.soft : Colors.transparent, borderRadius: BorderRadius.circular(14)),
      height: 52,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 30,
            child: Column(
              children: [
                Expanded(child: Container(width: 2, color: first ? Colors.transparent : c.line)),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isNext ? c.primary : (muted ? c.muted : c.bg),
                    border: Border.all(color: isNext ? c.primary : c.muted, width: 2),
                  ),
                ),
                Expanded(child: Container(width: 2, color: last ? Colors.transparent : c.line)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                prayer.label,
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: isNext ? c.primary : (muted ? c.muted : c.ink)),
              ),
            ),
          ),
          Center(
            child: Text(
              formatTime(time),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: isNext ? c.primary : (muted ? c.muted : c.ink),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 60,
            child: prayer.isFard
                ? Center(
                    child: Switch(
                      value: enabled,
                      onChanged: (v) async {
                        unawaited(HapticFeedback.selectionClick());
                        await settings.setAdzanEnabled(prayer, v);
                        if (!context.mounted) return;
                        showToast(context, 'Notifikasi ${prayer.label} ${v ? 'dinyalakan' : 'dimatikan'}');
                        unawaited(context.read<AppServices>().rescheduleAdzan());
                      },
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

/// Pilih lokasi: GPS atau daftar kota.
Future<void> showLocationPicker(BuildContext context) {
  return showModalBottomSheet<void>(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => const _LocationSheet());
}

class _LocationSheet extends StatefulWidget {
  const _LocationSheet();

  @override
  State<_LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends State<_LocationSheet> {
  String _filter = '';
  bool _locating = false;
  String? _error;

  Future<void> _useGps() async {
    setState(() {
      _locating = true;
      _error = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw 'Layanan lokasi (GPS) di HP sedang mati. Nyalakan dulu, atau pilih kota dari daftar.';
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied) {
        throw 'Izin lokasi ditolak. Pilih kota dari daftar di bawah.';
      }
      if (perm == LocationPermission.deniedForever) {
        throw 'Izin lokasi ditolak permanen. Izinkan lewat Pengaturan HP, atau pilih kota dari daftar.';
      }
      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }
      if (pos == null) throw 'Lokasi belum didapat. Coba lagi di tempat terbuka, atau pilih kota dari daftar.';
      final near = nearestCity(pos.latitude, pos.longitude);
      await _save(SavedLocation(lat: pos.latitude, lng: pos.longitude, label: 'Sekitar ${near.name}'));
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _save(SavedLocation loc) async {
    final services = context.read<AppServices>();
    await services.settings.setLocation(loc);
    unawaited(services.rescheduleAdzan());
    if (!mounted) return;
    Navigator.of(context).pop();
    showToast(context, 'Lokasi diganti ke ${loc.label}');
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final f = _filter.trim().toLowerCase();
    final cities = f.isEmpty ? kCities : kCities.where((x) => x.name.toLowerCase().contains(f) || x.province.toLowerCase().contains(f)).toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        children: [
          const Text('Lokasi jadwal sholat', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _locating ? null : _useGps,
            icon: _locating
                ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: c.onPrimary))
                : const Icon(Icons.my_location_rounded, size: 18),
            label: Text(_locating ? 'Mencari lokasi...' : 'Gunakan lokasi saat ini'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: TextStyle(fontSize: 12.5, color: c.warn, height: 1.45)),
            ),
          const SizedBox(height: 14),
          TextField(
            onChanged: (v) => setState(() => _filter = v),
            decoration: InputDecoration(
              hintText: 'Cari kota atau provinsi',
              prefixIcon: Icon(Icons.search_rounded, color: c.muted),
            ),
          ),
          const SizedBox(height: 6),
          for (final city in cities)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(city.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(city.province, style: TextStyle(color: c.muted, fontSize: 12)),
              onTap: () => _save(SavedLocation(lat: city.lat, lng: city.lng, label: city.name)),
            ),
        ],
      ),
    );
  }
}

/// Jadwal sholat sebulan untuk lokasi tersimpan.
class MonthlySchedulePage extends StatefulWidget {
  const MonthlySchedulePage({super.key});

  @override
  State<MonthlySchedulePage> createState() => _MonthlySchedulePageState();
}

class _MonthlySchedulePageState extends State<MonthlySchedulePage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final loc = context.watch<SettingsStore>().location;
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final today = dateOnly(DateTime.now());
    const shown = [Prayer.imsak, Prayer.subuh, Prayer.dzuhur, Prayer.ashar, Prayer.maghrib, Prayer.isya];
    const cellStyle = TextStyle(fontSize: 12.5, fontFeatures: [FontFeature.tabularFigures()]);

    return AnnotatedRegion(
      value: overlayFor(context),
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Jadwal sebulan'),
              Text(
                loc.label,
                style: TextStyle(fontSize: 12, color: c.muted, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
        body: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Bulan sebelumnya',
                  onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    '${kBulan[_month.month - 1]} ${_month.year}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Bulan berikutnya',
                  onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  const SizedBox(
                    width: 34,
                    child: Text('Tgl', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
                  for (final p in shown)
                    Expanded(
                      child: Text(
                        p.label,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.muted),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 16 + MediaQuery.paddingOf(context).bottom),
                itemCount: days,
                itemBuilder: (context, i) {
                  final date = DateTime(_month.year, _month.month, i + 1);
                  final day = computePrayerDay(date, loc.lat, loc.lng);
                  final isToday = date == today;
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: isToday ? c.soft : null,
                      borderRadius: BorderRadius.circular(10),
                      border: isToday ? null : Border(bottom: BorderSide(color: c.line)),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 34,
                          child: Text(
                            '${i + 1}',
                            style: cellStyle.copyWith(fontWeight: FontWeight.w800, color: isToday ? c.primary : c.ink),
                          ),
                        ),
                        for (final p in shown)
                          Expanded(
                            child: Text(
                              formatTime(day[p]),
                              textAlign: TextAlign.center,
                              style: cellStyle.copyWith(color: isToday ? c.primary : c.ink),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
