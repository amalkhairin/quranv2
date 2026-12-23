import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/painted_icons.dart';
import '../../data/quran_database.dart';
import '../../services/app_services.dart';
import '../../services/notification_service.dart';
import '../shell/main_shell.dart';

/// Penyiapan data: seluruh surat, terjemahan, tafsir, dan doa dimuat dari aset
/// ke database HP. Hanya terjadi sekali setelah install (atau saat data diperbarui).
class SetupPage extends StatefulWidget {
  const SetupPage({super.key});

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  InstallProgress? _progress;
  String? _error;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    final services = context.read<AppServices>();
    setState(() {
      _error = null;
      _progress = null;
    });
    try {
      await for (final p in services.database.install()) {
        if (!mounted) return;
        setState(() => _progress = p);
      }
      await services.repo.loadBasics();
      if (!mounted) return;
      setState(() => _finishing = true);
      await _askPermission(services);
      unawaited(services.rescheduleAll());
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 450),
          pageBuilder: (_, _, _) => const MainShell(),
          transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    }
  }

  Future<void> _askPermission(AppServices services) async {
    if (services.settings.askedNotificationPermission) return;
    await services.settings.setAskedNotificationPermission();
    await NotificationService.instance.requestPermission();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.light;
    final p = _progress;
    final fraction = _finishing ? 1.0 : (p?.fraction ?? 0);
    final steps = <(String, bool, bool)>[
      ('Daftar surat dan juz', p != null, p == null),
      ('Ayat, latin, terjemahan, dan tafsir', p != null && p.step != InstallStep.surah, p?.step == InstallStep.surah),
      ('Doa harian', p?.step == InstallStep.done || _finishing, p?.step == InstallStep.doa),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: c.primary),
      child: Scaffold(
        backgroundColor: c.primary,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
            child: Column(
              children: [
                const Spacer(),
                SizedBox(
                  width: 168,
                  height: 168,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: fraction),
                          duration: const Duration(milliseconds: 300),
                          builder: (_, v, _) => CircularProgressIndicator(
                            value: v,
                            strokeWidth: 6,
                            strokeCap: StrokeCap.round,
                            color: Colors.white,
                            backgroundColor: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                      ),
                      const AppLogo(size: 84),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  _error != null ? 'Penyiapan data terhenti' : (_finishing ? 'Siap dibaca' : 'Menyiapkan Al-Quran'),
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  _error != null
                      ? 'Coba lagi. Data tersimpan di HP, tidak butuh internet.'
                      : 'Hanya sekali setelah install. Setelah ini semua bisa dibaca tanpa internet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.82), fontSize: 13, height: 1.5),
                ),
                const SizedBox(height: 20),
                if (_error == null)
                  Text(
                    _finishing
                        ? '6.236 ayat · 114 surat · 227 doa'
                        : p == null
                        ? 'Memulai...'
                        : p.step == InstallStep.surah
                        ? 'Surat ${p.done < p.total ? p.done + 1 : p.total} dari ${p.total} · ${p.label}'
                        : 'Menyimpan doa harian',
                    style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]),
                  ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(18)),
                  child: Column(
                    children: [
                      for (final (label, done, active) in steps)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 22,
                                height: 22,
                                child: done
                                    ? const Icon(Icons.check_circle_rounded, color: Colors.white, size: 22)
                                    : active && _error == null
                                    ? const Padding(
                                        padding: EdgeInsets.all(3),
                                        child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                                      )
                                    : Icon(Icons.radio_button_unchecked_rounded, color: Colors.white.withValues(alpha: 0.5), size: 22),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  label,
                                  style: TextStyle(color: Colors.white.withValues(alpha: done || active ? 1 : 0.6), fontSize: 13.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Detail: $_error',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: c.primary),
                      onPressed: _run,
                      child: const Text('Coba lagi'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
