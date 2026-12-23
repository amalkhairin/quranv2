import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';

class NotchNavItem {
  const NotchNavItem({required this.icon, required this.label});
  final IconData icon;
  final String label;
}

/// Navigasi bawah mengambang dengan lekukan (notch). Ikon aktif berada di
/// lingkaran di atas lekukan; lekukan dan lingkaran bergeser bersama ke ikon
/// yang dipilih dengan satu animasi.
class NotchNavBar extends StatefulWidget {
  const NotchNavBar({super.key, required this.items, required this.index, required this.onChanged});

  final List<NotchNavItem> items;
  final int index;
  final ValueChanged<int> onChanged;

  static const double barHeight = 64;
  static const double fabSize = 48;
  static const double overflow = 22;

  /// Tinggi total yang perlu disisakan konten di bawah layar.
  static const double totalHeight = barHeight + 14;

  @override
  State<NotchNavBar> createState() => _NotchNavBarState();
}

class _NotchNavBarState extends State<NotchNavBar> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  late final Animation<double> _curve = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
  late double _from = widget.index.toDouble();
  late double _to = widget.index.toDouble();

  static const double _padX = 31;

  @override
  void didUpdateWidget(NotchNavBar old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _from = _position;
      _to = widget.index.toDouble();
      if (MediaQuery.of(context).disableAnimations) {
        _ctrl.value = 1;
      } else {
        _ctrl.forward(from: 0);
      }
    }
  }

  double get _position => _from + (_to - _from) * _curve.value;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  double _slotX(double index, double width) {
    final n = widget.items.length;
    return _padX + (width - 2 * _padX) / (2 * n) * (2 * index + 1);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: NotchNavBar.barHeight + NotchNavBar.overflow,
      child: LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth;
        return AnimatedBuilder(
          animation: _curve,
          builder: (context, _) {
            final x = _slotX(_position, width);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: NotchNavBar.barHeight,
                  child: CustomPaint(painter: _NotchPainter(x: x, color: c.surface, shadow: dark ? Colors.black : const Color(0xFF0A1E14))),
                ),
                for (var i = 0; i < widget.items.length; i++)
                  Positioned(
                    left: _slotX(i.toDouble(), width) - 28,
                    bottom: 0,
                    width: 56,
                    height: NotchNavBar.barHeight,
                    child: _NavButton(
                      item: widget.items[i],
                      active: i == widget.index,
                      color: c.muted,
                      onTap: () {
                        if (i == widget.index) return;
                        HapticFeedback.selectionClick();
                        widget.onChanged(i);
                      },
                    ),
                  ),
                Positioned(
                  left: x - 40,
                  bottom: 6,
                  width: 80,
                  child: IgnorePointer(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        widget.items[widget.index].label,
                        key: ValueKey(widget.index),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.primary),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: x - NotchNavBar.fabSize / 2,
                  top: 0,
                  width: NotchNavBar.fabSize,
                  height: NotchNavBar.fabSize,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: c.primary,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: c.primary.withValues(alpha: 0.45), blurRadius: 18, offset: const Offset(0, 8), spreadRadius: -6)],
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 380),
                        switchInCurve: Curves.elasticOut,
                        switchOutCurve: Curves.easeIn,
                        transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: FadeTransition(opacity: anim, child: child)),
                        child: Icon(widget.items[widget.index].icon, key: ValueKey(widget.index), color: c.onPrimary, size: 22),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      }),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.active, required this.color, required this.onTap});
  final NotchNavItem item;
  final bool active;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: item.label,
      child: InkResponse(
        onTap: onTap,
        radius: 28,
        child: Center(
          child: AnimatedSlide(
            offset: active ? const Offset(0, -0.6) : Offset.zero,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            child: AnimatedOpacity(
              opacity: active ? 0 : 1,
              duration: const Duration(milliseconds: 250),
              child: Icon(item.icon, color: color, size: 24),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotchPainter extends CustomPainter {
  _NotchPainter({required this.x, required this.color, required this.shadow});
  final double x;
  final Color color;
  final Color shadow;

  static const double r = 22;
  static const double half = 40;
  static const double depth = 31;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(x - half, 0)
      ..cubicTo(x - 28, 0, x - 30, depth, x, depth)
      ..cubicTo(x + 30, depth, x + 28, 0, x + half, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();
    canvas.drawShadow(path.shift(const Offset(0, 4)), shadow.withValues(alpha: 0.35), 10, false);
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_NotchPainter old) => old.x != x || old.color != color || old.shadow != shadow;
}
