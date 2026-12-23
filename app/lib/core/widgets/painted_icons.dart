import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Ikon api streak sedekah (digambar dari path, viewBox 24x24).
class FlameIcon extends StatelessWidget {
  const FlameIcon({super.key, this.size = 30, this.lit = true, required this.top, required this.bottom});

  final double size;
  final bool lit;
  final Color top;
  final Color bottom;

  @override
  Widget build(BuildContext context) {
    Widget icon = CustomPaint(size: Size.square(size), painter: _FlamePainter(top, bottom));
    if (!lit) {
      icon = Opacity(
        opacity: 0.55,
        child: ColorFiltered(colorFilter: const ColorFilter.matrix(_grayscale), child: icon),
      );
    }
    return icon;
  }

  static const List<double> _grayscale = [
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ];
}

class _FlamePainter extends CustomPainter {
  _FlamePainter(this.top, this.bottom);
  final Color top;
  final Color bottom;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final outer = Path()
      ..moveTo(12.6, 2.2)
      ..cubicTo(13.0, 5.1, 11.6, 6.8, 10.0, 8.6)
      ..cubicTo(8.4, 10.4, 6.5, 12.3, 6.5, 15.2)
      ..arcToPoint(const Offset(17.5, 15.2), radius: const Radius.circular(5.5), clockwise: false)
      ..cubicTo(17.5, 12.8, 16.4, 11.1, 15.3, 9.8)
      ..cubicTo(15.4, 11.3, 14.9, 12.5, 13.8, 13.0)
      ..cubicTo(14.4, 9.1, 13.2, 5.1, 12.6, 2.2)
      ..close();
    final gradient = Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom])
          .createShader(const Rect.fromLTWH(0, 2, 24, 19));
    canvas.drawPath(outer, gradient);
    final inner = Path()
      ..moveTo(12.0, 21.0)
      ..cubicTo(10.3, 21.0, 9.2, 19.8, 9.2, 18.3)
      ..cubicTo(9.2, 16.7, 10.5, 15.8, 11.2, 14.7)
      ..cubicTo(11.6, 15.7, 12.5, 16.1, 13.1, 15.8)
      ..cubicTo(13.6, 16.6, 13.8, 17.3, 13.8, 18.2)
      ..cubicTo(13.8, 19.8, 12.9, 21.0, 12.0, 21.0)
      ..close();
    canvas.drawPath(inner, Paint()..color = const Color(0xE6FFE3A3));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlamePainter old) => old.top != top || old.bottom != bottom;
}

/// Api yang bergoyang pelan, dipakai saat sudah check-in.
class FlickerFlame extends StatefulWidget {
  const FlickerFlame({super.key, required this.size, required this.top, required this.bottom});
  final double size;
  final Color top;
  final Color bottom;

  @override
  State<FlickerFlame> createState() => _FlickerFlameState();
}

class _FlickerFlameState extends State<FlickerFlame> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value * 2 * math.pi;
        return Transform(
          alignment: const Alignment(0, 0.8),
          transform: Matrix4.identity()
            ..rotateZ(math.sin(t) * 0.035)
            ..scaleByDouble(1 + math.sin(t * 2) * 0.03, 1 - math.sin(t * 2) * 0.025, 1, 1),
          child: child,
        );
      },
      child: FlameIcon(size: widget.size, top: widget.top, bottom: widget.bottom),
    );
  }
}

/// Lencana nomor berbentuk bintang 8 sudut (dua persegi diputar).
class StarNumber extends StatelessWidget {
  const StarNumber({super.key, required this.text, required this.color, this.size = 36});
  final String text;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _StarPainter(color),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              fontSize: text.length > 2 ? size * 0.28 : size * 0.33,
              fontWeight: FontWeight.w700,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final inset = size.width * 0.17;
    final rect = RRect.fromRectAndRadius(Rect.fromLTWH(inset, inset, size.width - inset * 2, size.height - inset * 2), const Radius.circular(4));
    canvas.drawRRect(rect, paint);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(math.pi / 4);
    canvas.translate(-size.width / 2, -size.height / 2);
    canvas.drawRRect(rect, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.color != color;
}

/// Siluet masjid untuk dekorasi kartu (viewBox 160x90).
class MosquePainter extends CustomPainter {
  MosquePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 160, size.height / 90);
    final path = Path();
    void minaret(double x) {
      path
        ..moveTo(x, 90)
        ..lineTo(x, 52)
        ..lineTo(x + 7, 52)
        ..lineTo(x + 7, 36)
        ..lineTo(x + 11, 28)
        ..lineTo(x + 15, 36)
        ..lineTo(x + 15, 52)
        ..lineTo(x + 22, 52)
        ..lineTo(x + 22, 90)
        ..close();
    }

    minaret(14);
    minaret(124);
    path
      ..moveTo(44, 90)
      ..lineTo(44, 62)
      ..cubicTo(44, 46, 58, 36, 80, 26)
      ..cubicTo(102, 36, 116, 46, 116, 62)
      ..lineTo(116, 90)
      ..close()
      ..moveTo(78, 26)
      ..lineTo(78, 12)
      ..arcToPoint(const Offset(82, 12), radius: const Radius.circular(2))
      ..lineTo(82, 26)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(MosquePainter old) => old.color != color;
}

/// Logo aplikasi: bintang 8 sudut dengan buku terbuka (sama dengan ikon launcher).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 96});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset('assets/images/logo.png', width: size, height: size, filterQuality: FilterQuality.medium);
  }
}
