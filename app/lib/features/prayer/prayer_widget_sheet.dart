import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/common.dart';
import '../../services/prayer_widget.dart';
import '../settings/settings_store.dart';

/// Lembar "Widget layar utama": pratinjau widget dengan data pengguna, lalu tombol
/// untuk menambahkannya langsung ke layar utama (atau petunjuk manual).
Future<void> showPrayerWidgetSheet(BuildContext context) {
  return showModalBottomSheet<void>(context: context, useSafeArea: true, isScrollControlled: true, builder: (_) => const _PrayerWidgetSheet());
}

class _PrayerWidgetSheet extends StatefulWidget {
  const _PrayerWidgetSheet();

  @override
  State<_PrayerWidgetSheet> createState() => _PrayerWidgetSheetState();
}

class _PrayerWidgetSheetState extends State<_PrayerWidgetSheet> {
  Timer? _tick;
  bool _canPin = false;
  int _installed = 0;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final canPin = await PrayerWidget.canPin();
    final installed = await PrayerWidget.installedCount();
    if (!mounted) return;
    setState(() {
      _canPin = canPin;
      _installed = installed;
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _add() async {
    final settings = context.read<SettingsStore>();
    await PrayerWidget.sync(settings);
    final ok = await PrayerWidget.requestPin();
    if (!mounted) return;
    showToast(context, ok ? 'Konfirmasi di layar untuk menambahkan widget' : 'Tambahkan secara manual lewat menu widget di layar utama');
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final s = context.watch<SettingsStore>();
    final now = DateTime.now();
    final snapshot = widgetSnapshotAt(buildPrayerWidgetData(now: now, location: s.location, hijriAdjust: s.hijriAdjust, days: 2), now);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Widget jadwal sholat', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            'Waktu sholat berikutnya dan hitung mundurnya langsung di layar utama, tanpa membuka aplikasi. Ketuk widget untuk membuka jadwal lengkap.',
            style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.5),
          ),
          const SizedBox(height: 16),
          if (snapshot != null) PrayerWidgetPreview(snapshot: snapshot, now: now),
          const SizedBox(height: 16),
          if (_installed > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded, size: 18, color: c.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Widget sudah terpasang di layar utama',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.primary),
                    ),
                  ),
                ],
              ),
            ),
          if (_canPin)
            FilledButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add_to_home_screen_rounded, size: 20),
              label: Text(_installed > 0 ? 'Tambah satu lagi' : 'Tambahkan ke layar utama'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            ),
          const SizedBox(height: 12),
          Text(
            'Cara manual: tekan lama area kosong di layar utama, pilih Widget, cari Al-Quran, lalu seret "Jadwal Sholat". Ukurannya bisa diubah; versi kecil menampilkan sholat berikutnya saja.',
            style: TextStyle(fontSize: 12, color: c.muted, height: 1.5),
          ),
        ],
      ),
    );
  }
}

/// Tiruan widget Android (ukuran 4x2) untuk pratinjau di aplikasi.
class PrayerWidgetPreview extends StatelessWidget {
  const PrayerWidgetPreview({super.key, required this.snapshot, required this.now});
  final WidgetSnapshot snapshot;
  final DateTime now;

  static const _white = Colors.white;
  static const _soft = Color(0xD9FFFFFF);
  static const _muted = Color(0xB3FFFFFF);
  static const _passed = Color(0x80FFFFFF);
  static const _pill = Color(0x2BFFFFFF);

  @override
  Widget build(BuildContext context) {
    final sn = snapshot;
    final left = sn.nextTime.difference(now);
    return MediaQuery.withNoTextScaling(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF12875F), Color(0xFF08583F)]),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              right: 8,
              bottom: 0,
              child: CustomPaint(size: const Size(132, 66), painter: _MosquePainter()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Menuju ${sn.nextName}',
                          maxLines: 1,
                          style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                      ),
                      if (sn.hijri.isNotEmpty)
                        Text(
                          sn.hijri,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _muted, fontSize: 11.5),
                        ),
                    ],
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          formatTime(sn.nextTime),
                          style: const TextStyle(
                            color: _white,
                            fontSize: 34,
                            fontWeight: FontWeight.w500,
                            height: 1.15,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: _pill, borderRadius: BorderRadius.circular(12)),
                            child: Text(
                              'dalam ${_chrono(left)}',
                              style: const TextStyle(color: _white, fontSize: 13, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()]),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            sn.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _muted, fontSize: 11),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (var i = 0; i < sn.names.length; i++)
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            decoration: BoxDecoration(color: i == sn.nextIndex ? _pill : null, borderRadius: BorderRadius.circular(12)),
                            child: Column(
                              children: [
                                Text(sn.names[i], maxLines: 1, style: TextStyle(color: sn.passed(i, now) ? _passed : _soft, fontSize: 10.5)),
                                Text(
                                  formatTime(sn.times[i]),
                                  maxLines: 1,
                                  style: TextStyle(color: sn.passed(i, now) ? _passed : _white, fontSize: 13.5, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Format Chronometer Android: "M:SS" di bawah satu jam, "H:MM:SS" di atasnya.
  static String _chrono(Duration d) {
    final s = d.inSeconds.clamp(0, 1 << 31);
    final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}';
  }
}

/// Siluet masjid yang sama dengan `widget_mosque.xml` (viewport 120x60).
class _MosquePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120, size.height / 60);
    final p = Paint()..color = const Color(0x1AFFFFFF);
    canvas.drawPath(
      Path()
        ..addPolygon(const [Offset(6, 60), Offset(6, 18), Offset(10, 10), Offset(14, 18), Offset(14, 60)], true)
        ..addPolygon(const [Offset(106, 60), Offset(106, 18), Offset(110, 10), Offset(114, 18), Offset(114, 60)], true)
        ..addRect(const Rect.fromLTRB(30, 36, 90, 60))
        ..addArc(const Rect.fromLTRB(32, 12, 88, 60), 3.14159265, 3.14159265)
        ..addRect(const Rect.fromLTRB(59, 3, 61, 13)),
      p,
    );
  }

  @override
  bool shouldRepaint(_MosquePainter old) => false;
}
