import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/common.dart';
import '../../services/app_services.dart';
import '../../services/notification_health.dart';
import '../../services/notification_service.dart';
import '../settings/settings_store.dart';

String _brandLabel(String m) => m.isEmpty ? 'ini' : m[0].toUpperCase() + m.substring(1);

Future<void> _fixNotifications(AppServices services) async {
  final granted = await NotificationService.instance.requestPermission();
  // Kalau sudah pernah ditolak permanen, dialog sistem tidak muncul lagi: buka pengaturan aplikasi.
  if (!granted || !(await NotificationService.instance.notificationsEnabled())) {
    await SystemSettings.openAppSettings();
  }
  await services.refreshHealth();
}

Future<void> _fixExact(AppServices services) async {
  await NotificationService.instance.requestExactAlarms();
  await services.refreshHealth();
}

Future<void> _fixBattery(AppServices services) async {
  await SystemSettings.requestIgnoreBatteryOptimizations();
  // Hasil dialog sistem baru terlihat setelah kembali ke aplikasi; MainShell memeriksa ulang saat resume.
  await services.refreshHealth();
}

/// Peringatan singkat kalau ada hal yang membuat notifikasi tidak muncul
/// atau terlambat. Tidak tampil apa-apa kalau semuanya sudah beres.
class NotificationHealthBanner extends StatelessWidget {
  const NotificationHealthBanner({super.key, this.padding = const EdgeInsets.only(top: 12)});
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final services = context.read<AppServices>();
    final dismissed = context.select<SettingsStore, bool>((s) => s.batteryHintDismissed);
    return ValueListenableBuilder<NotificationHealth?>(
      valueListenable: services.health,
      builder: (context, h, _) {
        if (h == null) return const SizedBox.shrink();
        final String text;
        final String action;
        final Future<void> Function() fix;
        var canDismiss = false;
        if (!h.notifications) {
          text = 'Notifikasi dimatikan untuk aplikasi ini, jadi adzan dan pengingat sedekah tidak akan muncul.';
          action = 'Izinkan notifikasi';
          fix = () => _fixNotifications(services);
        } else if (!h.exactAlarms) {
          text = 'Izinkan "Alarm & pengingat" supaya adzan dan pengingat sedekah muncul tepat waktu. Tanpa izin ini Android bisa menundanya sampai 1 jam.';
          action = 'Izinkan alarm';
          fix = () => _fixExact(services);
        } else if (!h.batteryUnrestricted && !dismissed) {
          text = 'Supaya adzan dan pengingat sedekah tetap muncul saat aplikasi ditutup, izinkan aplikasi berjalan di latar belakang.';
          action = 'Izinkan';
          fix = () => _fixBattery(services);
          canDismiss = true;
        } else {
          return const SizedBox.shrink();
        }
        final c = AppColors.of(context);
        return Padding(
          padding: padding,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 6),
            decoration: BoxDecoration(color: c.flameSoft, borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.notifications_off_outlined, size: 18, color: c.warn),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(text, style: TextStyle(fontSize: 12.5, height: 1.45, color: c.ink)),
                    ),
                  ],
                ),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 2,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ReliabilityPage())),
                      child: const Text('Detail'),
                    ),
                    if (canDismiss) TextButton(onPressed: () => context.read<SettingsStore>().setBatteryHintDismissed(), child: const Text('Nanti')),
                    FilledButton.tonal(onPressed: fix, child: Text(action)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Ditampilkan sekali: tawarkan izin berjalan di latar belakang.
Future<void> maybeAskBackground(BuildContext context) async {
  final services = context.read<AppServices>();
  final settings = services.settings;
  if (settings.askedBackground) return;
  final h = services.health.value ?? await services.refreshHealth();
  if (h.batteryUnrestricted || !context.mounted) {
    await settings.setAskedBackground();
    return;
  }
  await settings.setAskedBackground();
  if (!context.mounted) return;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.notifications_active_outlined),
      title: const Text('Biar pengingat tetap jalan'),
      content: const Text(
        'Adzan dan pengingat sedekah dijadwalkan oleh sistem Android, jadi tetap muncul walau aplikasi ditutup. '
        'Supaya penghemat baterai tidak menahannya, izinkan aplikasi berjalan di latar belakang. '
        'Ini tidak membuat baterai boros karena aplikasi hanya aktif sebentar saat notifikasi muncul.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Nanti')),
        FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Izinkan')),
      ],
    ),
  );
  if (ok == true) {
    await _fixBattery(services);
  } else {
    await settings.setBatteryHintDismissed();
  }
}

/// Checklist semua hal yang menentukan notifikasi muncul saat aplikasi ditutup,
/// plus notifikasi uji.
class ReliabilityPage extends StatelessWidget {
  const ReliabilityPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final services = context.read<AppServices>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('Keandalan notifikasi')),
        body: ValueListenableBuilder<NotificationHealth?>(
          valueListenable: services.health,
          builder: (context, h, _) {
            Widget status(bool? ok) => Icon(ok == true ? Icons.check_circle_rounded : Icons.error_outline_rounded, color: ok == true ? c.primary : c.warn);
            String sub(bool? ok, String good, String bad) => ok == null ? 'Memeriksa...' : (ok ? good : bad);
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              children: [
                Text(
                  'Adzan dan pengingat sedekah dijadwalkan oleh sistem Android, jadi tetap muncul walau aplikasi sudah ditutup. Pastikan semua di bawah ini bertanda centang.',
                  style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.5),
                ),
                const SizedBox(height: 6),
                const GroupLabel('Izin'),
                SettingGroup(
                  children: [
                    SettingRow(
                      icon: Icons.notifications_outlined,
                      title: 'Izin notifikasi',
                      subtitle: sub(h?.notifications, 'Diizinkan', 'Belum diizinkan, ketuk untuk mengizinkan'),
                      trailing: status(h?.notifications),
                      onTap: () => _fixNotifications(services),
                    ),
                    SettingRow(
                      icon: Icons.alarm_rounded,
                      title: 'Alarm tepat waktu',
                      subtitle: sub(h?.exactAlarms, 'Diizinkan', 'Belum diizinkan, notifikasi bisa terlambat sampai 1 jam'),
                      trailing: status(h?.exactAlarms),
                      onTap: () => _fixExact(services),
                    ),
                    SettingRow(
                      icon: Icons.battery_charging_full_rounded,
                      title: 'Berjalan di latar belakang',
                      subtitle: sub(h?.batteryUnrestricted, 'Tidak dibatasi penghemat baterai', 'Dibatasi penghemat baterai, ketuk untuk mengizinkan'),
                      trailing: status(h?.batteryUnrestricted),
                      onTap: () => _fixBattery(services),
                    ),
                  ],
                ),
                if (h != null && h.needsAutostart) ...[
                  const GroupLabel('Khusus HP ini'),
                  SettingGroup(
                    children: [
                      SettingRow(
                        icon: Icons.restart_alt_rounded,
                        title: 'Mulai otomatis (Autostart)',
                        subtitle:
                            'HP ${_brandLabel(h.manufacturer)} biasanya menghentikan aplikasi yang ditutup sehingga jadwal notifikasi ikut terhapus. '
                            'Aktifkan Autostart untuk Al-Quran, dan di menu Baterai pilih "Tanpa batasan".',
                        onTap: () async {
                          final opened = await SystemSettings.openAutostartSettings();
                          if (!opened && context.mounted) {
                            showToast(context, 'Cari menu Autostart atau Baterai di info aplikasi');
                          }
                        },
                      ),
                    ],
                  ),
                ],
                const GroupLabel('Coba'),
                SettingGroup(
                  children: [
                    SettingRow(
                      icon: Icons.send_rounded,
                      title: 'Kirim notifikasi uji',
                      subtitle: 'Muncul 1 menit lagi. Tutup aplikasi untuk memastikan notifikasi tetap muncul.',
                      onTap: () async {
                        final when = await NotificationService.instance.scheduleTest();
                        if (!context.mounted) return;
                        if (when == null) {
                          showToast(context, 'Notifikasi uji gagal dijadwalkan');
                          return;
                        }
                        await showDialog<void>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Notifikasi uji dijadwalkan'),
                            content: Text(
                              'Muncul sekitar jam ${formatTime(when)}. Sekarang tutup aplikasi (geser dari daftar aplikasi terbaru), lalu tunggu.\n\n'
                              'Kalau tidak muncul, periksa lagi izin di halaman ini.',
                            ),
                            actions: [FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Oke'))],
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Notifikasi dijadwalkan untuk 14 hari ke depan dan diperbarui setiap kali aplikasi dibuka. Jadwal juga dipulihkan otomatis setelah HP dinyalakan ulang. '
                  'Kalau aplikasi dihentikan paksa ("Paksa berhenti" di info aplikasi), Android menghapus semua jadwalnya sampai aplikasi dibuka lagi.',
                  style: TextStyle(fontSize: 12, color: c.muted, height: 1.5),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
