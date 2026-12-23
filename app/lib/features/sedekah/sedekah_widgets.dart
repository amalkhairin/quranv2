import 'dart:async';
import 'dart:math' as math;

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/painted_icons.dart';
import '../settings/settings_store.dart';
import 'messages.dart';
import 'sedekah_store.dart';

/// Catat sedekah hari ini, lalu tampilkan toast atau perayaan milestone.
Future<void> performCheckIn(BuildContext context) async {
  final store = context.read<SedekahStore>();
  final result = await store.checkIn();
  if (!context.mounted) return;
  if (result.alreadyDone) {
    showToast(context, 'Hari ini sudah tercatat. Sampai jumpa besok');
    return;
  }
  final milestone = result.milestone;
  if (milestone != null) {
    unawaited(HapticFeedback.heavyImpact());
    await showMilestone(context, milestone, result.stats.current);
  } else {
    unawaited(HapticFeedback.mediumImpact());
    showToast(context, fill(pick(kDailyToasts), result.stats.current));
  }
}

/// Kartu streak di beranda.
class SedekahCard extends StatelessWidget {
  const SedekahCard({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final store = context.watch<SedekahStore>();
    final settings = context.watch<SettingsStore>();
    final s = store.stats;
    final done = s.doneToday;
    final next = nextMilestone(s.current);

    final String subtitle;
    if (done) {
      subtitle = next != null ? 'Tercatat hari ini · ${next.days - s.current} hari lagi menuju ${next.days}' : 'Tercatat hari ini';
    } else if (s.total > 0 && s.current == 0) {
      subtitle = 'Streak terputus. Rekor terbaikmu ${s.best} hari, mulai lagi hari ini';
    } else {
      subtitle = settings.sedekahReminder ? 'Belum sedekah hari ini · pengingat jam ${settings.reminderFirst.label}' : 'Belum sedekah hari ini';
    }

    final today = DateTime.now();
    return SurfaceCard(
      borderColor: done ? c.line : Color.lerp(c.line, c.flame, 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 58,
                height: 58,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(color: c.flameSoft, borderRadius: BorderRadius.circular(16)),
                      alignment: Alignment.center,
                      child: done
                          ? FlickerFlame(size: 30, top: c.flameLight, bottom: c.flame)
                          : FlameIcon(size: 30, lit: false, top: c.flameLight, bottom: c.flame),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 500),
                        switchInCurve: Curves.elasticOut,
                        transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                        child: Container(
                          key: ValueKey(s.current),
                          constraints: const BoxConstraints(minWidth: 24),
                          height: 24,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: c.flame,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: c.surface, width: 2),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${s.current}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Streak sedekah',
                      style: TextStyle(fontSize: 11, color: c.muted, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      s.current > 0 ? '${s.current} hari berturut-turut' : 'Mulai streak baru',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11.5, color: done ? c.muted : c.warn, fontWeight: done ? FontWeight.w400 : FontWeight.w600),
                    ),
                  ],
                ),
              ),
              TextButton(onPressed: () => showSedekahHistory(context), child: const Text('Riwayat')),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var off = 6; off >= 0; off--)
                Expanded(
                  child: _DayDot(
                    date: DateTime(today.year, today.month, today.day - off),
                    today: off == 0,
                    on: store.isChecked(DateTime(today.year, today.month, today.day - off)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: done
                ? Container(
                    key: const ValueKey('done'),
                    height: 46,
                    decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(14)),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_rounded, size: 18, color: c.primary),
                        const SizedBox(width: 6),
                        Text(
                          'Tercatat hari ini',
                          style: TextStyle(color: c.primary, fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                      ],
                    ),
                  )
                : SizedBox(
                    key: const ValueKey('todo'),
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => performCheckIn(context),
                      icon: const Icon(Icons.volunteer_activism_rounded, size: 18),
                      label: const Text('Sudah sedekah hari ini'),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.date, required this.today, required this.on});
  final DateTime date;
  final bool today;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutBack,
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: on ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.flameLight, c.flame]) : null,
            color: on ? null : (today ? c.flameSoft : c.line),
            border: today ? Border.all(color: c.flame, width: 2) : null,
          ),
          child: on ? const Icon(Icons.check_rounded, size: 15, color: Colors.white) : null,
        ),
        const SizedBox(height: 4),
        Text(
          kHariPendek[date.weekday - 1],
          style: TextStyle(fontSize: 10.5, fontWeight: today ? FontWeight.w800 : FontWeight.w600, color: today ? c.ink : c.muted),
        ),
      ],
    );
  }
}

/// Riwayat: statistik, kalender bulanan, dan catatan privasi.
Future<void> showSedekahHistory(BuildContext context) {
  return showModalBottomSheet<void>(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => const _HistorySheet());
}

class _HistorySheet extends StatefulWidget {
  const _HistorySheet();

  @override
  State<_HistorySheet> createState() => _HistorySheetState();
}

class _HistorySheetState extends State<_HistorySheet> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final store = context.watch<SedekahStore>();
    final s = store.stats;
    final now = DateTime.now();
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final leading = DateTime(_month.year, _month.month, 1).weekday - 1; // Senin di kolom pertama
    final isCurrentMonth = _month.year == now.year && _month.month == now.month;

    Widget stat(String value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()]),
            ),
            Text(label, style: TextStyle(fontSize: 11, color: c.muted)),
          ],
        ),
      ),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Riwayat sedekah', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          Row(
            children: [
              stat('${s.current}', 'Streak sekarang'),
              const SizedBox(width: 8),
              stat('${s.best}', 'Rekor terbaik'),
              const SizedBox(width: 8),
              stat('${s.total}', 'Total hari'),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              IconButton(
                onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
                icon: const Icon(Icons.chevron_left_rounded),
                tooltip: 'Bulan sebelumnya',
              ),
              Expanded(
                child: Text(
                  '${kBulan[_month.month - 1]} ${_month.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                onPressed: isCurrentMonth ? null : () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
                icon: const Icon(Icons.chevron_right_rounded),
                tooltip: 'Bulan berikutnya',
              ),
            ],
          ),
          Row(
            children: [
              for (final d in kHariPendek)
                Expanded(
                  child: Text(
                    d,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c.muted),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 5,
            crossAxisSpacing: 5,
            children: [
              for (var i = 0; i < leading; i++) const SizedBox.shrink(),
              for (var d = 1; d <= daysInMonth; d++)
                Builder(
                  builder: (context) {
                    final date = DateTime(_month.year, _month.month, d);
                    final on = store.isChecked(date);
                    final isToday = isCurrentMonth && d == now.day;
                    return Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        gradient: on ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.flameLight, c.flame]) : null,
                        color: on ? null : c.line.withValues(alpha: date.isAfter(now) ? 0.35 : 1),
                        border: isToday ? Border.all(color: c.ink, width: 2) : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$d',
                        style: TextStyle(fontSize: 11, fontWeight: on ? FontWeight.w700 : FontWeight.w500, color: on ? Colors.white : c.muted),
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lock_outline_rounded, size: 16, color: c.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Catatan ini hanya tersimpan di HP kamu dan tidak dibagikan. Tidak perlu mencatat nominal, cukup Allah yang tahu.',
                  style: TextStyle(fontSize: 12, color: c.muted, height: 1.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Dialog perayaan milestone dengan confetti.
Future<void> showMilestone(BuildContext context, Milestone milestone, int streak) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Tutup',
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: const Duration(milliseconds: 350),
    pageBuilder: (_, _, _) => _Celebration(milestone: milestone, streak: streak),
    transitionBuilder: (_, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: Tween(begin: 0.88, end: 1.0).animate(curved), child: child),
      );
    },
  );
}

class _Celebration extends StatefulWidget {
  const _Celebration({required this.milestone, required this.streak});
  final Milestone milestone;
  final int streak;

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration> with SingleTickerProviderStateMixin {
  final ConfettiController _confetti = ConfettiController(duration: const Duration(milliseconds: 1600));
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 14));
  late final String _title = pick(widget.milestone.titles);
  late final String _message = pick(widget.milestone.messages);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.of(context).disableAnimations) {
      if (!_spin.isAnimating) _spin.repeat();
      _confetti.play();
    }
  }

  @override
  void dispose() {
    _confetti.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final q = widget.milestone.quote;
    return Stack(
      alignment: Alignment.center,
      children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
            child: Material(
              color: c.surface,
              borderRadius: BorderRadius.circular(26),
              clipBehavior: Clip.antiAlias,
              // Bisa digulir supaya tetap utuh di HP kecil atau dengan huruf besar.
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 26, 20, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 112,
                      height: 112,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          RotationTransition(
                            turns: _spin,
                            child: CustomPaint(size: const Size.square(112), painter: _DashedRing(c.flame)),
                          ),
                          Container(
                            width: 92,
                            height: 92,
                            decoration: BoxDecoration(color: c.flameSoft, shape: BoxShape.circle),
                          ),
                          FlickerFlame(size: 58, top: c.flameLight, bottom: c.flame),
                          Positioned(
                            bottom: 0,
                            child: Container(
                              height: 30,
                              constraints: const BoxConstraints(minWidth: 44),
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: c.flame,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: c.surface, width: 3),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${widget.streak}',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.milestone.eyebrow.toUpperCase(),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.9, color: c.flame),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.25),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _message,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13.5, color: c.muted, height: 1.55),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(16)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('“${q.text}”', style: const TextStyle(fontSize: 12, height: 1.5)),
                          const SizedBox(height: 4),
                          Text(
                            q.source,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.primary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Alhamdulillah')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Align(
          alignment: const Alignment(0, -0.35),
          child: ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            emissionFrequency: 0.06,
            numberOfParticles: 22,
            maxBlastForce: 32,
            minBlastForce: 12,
            gravity: 0.25,
            colors: [c.flame, c.flameLight, c.primary, c.accent],
          ),
        ),
      ],
    );
  }
}

class _DashedRing extends CustomPainter {
  _DashedRing(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final rect = Offset.zero & size;
    const segments = 28;
    const sweep = 2 * math.pi / segments;
    for (var i = 0; i < segments; i++) {
      canvas.drawArc(rect.deflate(2), i * sweep, sweep * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedRing old) => old.color != color;
}
