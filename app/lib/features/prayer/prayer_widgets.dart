import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/utils/dates.dart';
import 'prayer_calc.dart';

/// Lintasan langit: matahari dari Terbit ke Maghrib (penanda Dzuhur dan Ashar),
/// atau bulan dari Maghrib ke Subuh (penanda Isya dan sepertiga malam).
/// Digambar pada kotak desain 300x150 lalu diskalakan.
class SkyArcPainter extends CustomPainter {
  SkyArcPainter({required this.arc, required this.now, required this.line, required this.done, required this.sun, required this.surface, required this.muted});

  final SkyArc arc;
  final DateTime now;
  final Color line, done, sun, surface, muted;

  static const double designW = 300;
  static const double designH = 150;

  Offset _point(double f) => Offset(150 - 130 * math.cos(math.pi * f), 128 - 104 * math.sin(math.pi * f));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final scale = size.width / designW;
    canvas.scale(scale, scale);

    canvas.drawLine(
      const Offset(6, 128),
      const Offset(294, 128),
      Paint()
        ..color = line
        ..strokeWidth = 1.5,
    );

    final track = Path()..addArc(const Rect.fromLTWH(20, 24, 260, 208), math.pi, math.pi);
    final metric = track.computeMetrics().first;

    // Lintasan dasar putus-putus.
    final dash = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (double d = 0; d < metric.length; d += 8) {
      canvas.drawPath(metric.extractPath(d, math.min(d + 3, metric.length)), dash);
    }

    final active = arc.isActive(now);
    final f = arc.fraction(now);
    // Untuk bulan sabit, garis berhenti sebelum menyentuh bulan supaya tidak terlihat di lekukannya.
    final progressEnd = metric.length * f - (arc.night && active ? 9 : 0);
    if (progressEnd > 0) {
      canvas.drawPath(
        metric.extractPath(0, progressEnd),
        Paint()
          ..color = done
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }

    for (final (label, t) in arc.markers) {
      final mf = arc.fraction(t);
      final p = _point(mf);
      canvas.drawCircle(p, 4, Paint()..color = surface);
      canvas.drawCircle(
        p,
        4,
        Paint()
          ..color = muted
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      // Dekat ufuk, lintasannya hampir tegak: label di atas akan tertimpa garis,
      // jadi taruh di sisi dalam lengkungan.
      final tp = _painter(label, muted);
      final Offset center;
      if (mf < 0.22) {
        center = p.translate(tp.width / 2 + 9, 0);
      } else if (mf > 0.78) {
        center = p.translate(-tp.width / 2 - 9, 0);
      } else {
        center = p.translate(0, -16);
      }
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
    }

    final sp = _point(f);
    final body = active ? sun : sun.withValues(alpha: 0.35);
    if (active) canvas.drawCircle(sp, 14, Paint()..color = sun.withValues(alpha: arc.night ? 0.16 : 0.22));
    if (arc.night) {
      // Bulan sabit: lingkaran dikurangi lingkaran yang digeser.
      final disc = Path()..addOval(Rect.fromCircle(center: sp, radius: 7.5));
      final bite = Path()..addOval(Rect.fromCircle(center: sp.translate(4, -3), radius: 6.5));
      canvas.drawPath(Path.combine(PathOperation.difference, disc, bite), Paint()..color = body);
    } else {
      canvas.drawCircle(sp, 7, Paint()..color = body);
    }

    _text(canvas, '${arc.startLabel} ${formatTime(arc.start)}', const Offset(38, 141), muted);
    _text(canvas, '${arc.endLabel} ${formatTime(arc.end)}', const Offset(260, 141), muted);
    canvas.restore();
  }

  TextPainter _painter(String s, Color color) => TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color, fontFamily: 'PlusJakartaSans'),
    ),
    textDirection: ui.TextDirection.ltr,
  )..layout();

  void _text(Canvas canvas, String s, Offset center, Color color) {
    final tp = _painter(s, color);
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  @override
  bool shouldRepaint(SkyArcPainter old) =>
      old.now.minute != now.minute ||
      old.arc.start != arc.start ||
      old.arc.night != arc.night ||
      old.line != line ||
      old.done != done ||
      old.sun != sun ||
      old.surface != surface ||
      old.muted != muted;
}

/// Kompas kecil dengan jarum ke arah kiblat (statis, utara di atas).
class QiblaPainter extends CustomPainter {
  QiblaPainter({required this.bearing, required this.ring, required this.needle, required this.ink});
  final double bearing;
  final Color ring, needle, ink;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2 - 2;
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = ring
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: 'U',
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: ink),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - r + 3));
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(bearing * math.pi / 180);
    final path = Path()
      ..moveTo(0, -r + 6)
      ..lineTo(5, 2)
      ..lineTo(0, -2)
      ..lineTo(-5, 2)
      ..close();
    canvas.drawPath(path, Paint()..color = needle);
    canvas.restore();
    canvas.drawCircle(center, 3, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(QiblaPainter old) => old.bearing != bearing || old.needle != needle || old.ring != ring;
}
