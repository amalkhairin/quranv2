import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/utils/dates.dart';
import '../features/prayer/prayer_calc.dart';
import '../features/sedekah/messages.dart';
import '../features/sedekah/streak.dart';
import '../features/settings/settings_store.dart';

const String kActionSedekahDone = 'sedekah_done';
const String kPayloadSedekah = 'sedekah';
const String kPayloadAdzan = 'adzan';

/// Notifikasi adzan dan pengingat sedekah, dijadwalkan untuk 14 hari ke depan.
/// Jadwal diperbarui setiap aplikasi dibuka, saat pengaturan berubah, dan
/// setelah check-in sedekah. Setelah HP restart, plugin memulihkan jadwalnya.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const int _adzanBase = 1000;
  static const int _sedekahBase = 3000;
  static const int _daysAhead = 14;
  static const Color _emerald = Color(0xFF0E7A5A);

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final StreamController<NotificationResponse> _responses = StreamController.broadcast();

  /// Respons notifikasi saat aplikasi sedang berjalan.
  Stream<NotificationResponse> get responses => _responses.stream;

  /// Respons notifikasi yang membuka aplikasi dari keadaan tertutup.
  NotificationResponse? takeLaunchResponse() {
    final r = _launchResponse;
    _launchResponse = null;
    return r;
  }

  NotificationResponse? _launchResponse;
  bool _ready = false;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_notify')),
      onDidReceiveNotificationResponse: _responses.add,
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch != null && launch.didNotificationLaunchApp) {
      _launchResponse = launch.notificationResponse;
    }
    final android = _android;
    if (android != null) {
      await android.createNotificationChannel(const AndroidNotificationChannel(
        'adzan',
        'Waktu sholat',
        description: 'Pemberitahuan saat waktu sholat tiba',
        importance: Importance.max,
      ));
      await android.createNotificationChannel(const AndroidNotificationChannel(
        'sedekah',
        'Pengingat sedekah',
        description: 'Pengingat check-in sedekah harian',
        importance: Importance.high,
      ));
    }
    _ready = true;
  }

  // Panggilan izin tidak boleh menggagalkan alur aplikasi, jadi error ditangkap
  // dan dianggap "diizinkan" (penjadwalan sendiri juga dijaga dengan try/catch).
  Future<T> _safe<T>(Future<T?> Function() call, T fallback) async {
    try {
      return await call() ?? fallback;
    } catch (e) {
      debugPrint('Notifikasi: $e');
      return fallback;
    }
  }

  Future<bool> requestPermission() => _safe(() async => _android?.requestNotificationsPermission(), true);

  Future<bool> notificationsEnabled() => _safe(() async => _android?.areNotificationsEnabled(), true);

  Future<bool> canScheduleExact() => _safe(() async => _android?.canScheduleExactNotifications(), true);

  Future<bool> requestExactAlarms() => _safe(() async => _android?.requestExactAlarmsPermission(), false);

  Future<AndroidScheduleMode> _mode() async =>
      await canScheduleExact() ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;

  static const int _testId = 4900;

  /// Notifikasi uji satu menit lagi, untuk memastikan notifikasi tetap muncul
  /// walau aplikasi ditutup. Mengembalikan waktu munculnya.
  Future<DateTime?> scheduleTest() async {
    if (!_ready) return null;
    final when = DateTime.now().add(const Duration(minutes: 1));
    try {
      await _plugin.zonedSchedule(
        id: _testId,
        title: 'Notifikasi uji berhasil',
        body: 'Pengingat sedekah dan adzan akan muncul seperti ini walau aplikasi ditutup.',
        scheduledDate: tz.TZDateTime.from(when, tz.UTC),
        payload: kPayloadSedekah,
        androidScheduleMode: await _mode(),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'sedekah',
            'Pengingat sedekah',
            channelDescription: 'Pengingat check-in sedekah harian',
            importance: Importance.high,
            priority: Priority.high,
            icon: 'ic_stat_notify',
            color: _emerald,
          ),
        ),
      );
      return when;
    } catch (e) {
      debugPrint('Notifikasi uji: $e');
      return null;
    }
  }

  Future<void> _cancelRange(int from, int to) async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final r in pending) {
      if (r.id >= from && r.id < to) await _plugin.cancel(id: r.id);
    }
  }

  Future<void> scheduleAdzan(SettingsStore settings) async {
    if (!_ready) return;
    await _cancelRange(_adzanBase, _adzanBase + _daysAhead * 10);
    final loc = settings.location;
    final now = DateTime.now();
    final mode = await _mode();
    for (var d = 0; d < _daysAhead; d++) {
      final day = computePrayerDay(DateTime(now.year, now.month, now.day + d), loc.lat, loc.lng);
      for (final p in Prayer.values) {
        if (!p.isFard || !settings.adzanEnabled(p)) continue;
        final time = day[p];
        if (!time.isAfter(now)) continue;
        await _plugin.zonedSchedule(
          id: _adzanBase + d * 10 + p.index,
          title: 'Waktu ${p.label} telah tiba',
          body: '${formatTime(time)} · ${loc.label}. Mari tunaikan sholat ${p.label}.',
          scheduledDate: tz.TZDateTime.from(time, tz.UTC),
          payload: kPayloadAdzan,
          androidScheduleMode: mode,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'adzan',
              'Waktu sholat',
              channelDescription: 'Pemberitahuan saat waktu sholat tiba',
              importance: Importance.max,
              priority: Priority.high,
              category: AndroidNotificationCategory.alarm,
              icon: 'ic_stat_notify',
              color: _emerald,
            ),
          ),
        );
      }
    }
  }

  Future<void> scheduleSedekah(SettingsStore settings, StreakStats stats) async {
    if (!_ready) return;
    await _cancelRange(_sedekahBase, _sedekahBase + _daysAhead * 2);
    if (!settings.sedekahReminder) return;
    final now = DateTime.now();
    final mode = await _mode();
    final times = [settings.reminderFirst, if (settings.reminderSecondEnabled) settings.reminderSecond];
    for (var d = 0; d < _daysAhead; d++) {
      if (d == 0 && stats.doneToday) continue;
      // Perkiraan streak pada hari itu kalau check-in terus dilakukan sampai sehari sebelumnya.
      final streak = d == 0 ? stats.current : (stats.doneToday ? stats.current + d - 1 : stats.current + d);
      for (var k = 0; k < times.length; k++) {
        final t = times[k];
        final when = DateTime(now.year, now.month, now.day + d, t.hour, t.minute);
        if (!when.isAfter(now)) continue;
        final text = streak <= 0 ? kReminderNoStreak : pick(k == 0 ? kReminders : kRemindersLate);
        await _plugin.zonedSchedule(
          id: _sedekahBase + d * 2 + k,
          title: text.title,
          body: fill(text.body, streak),
          scheduledDate: tz.TZDateTime.from(when, tz.UTC),
          payload: kPayloadSedekah,
          androidScheduleMode: mode,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'sedekah',
              'Pengingat sedekah',
              channelDescription: 'Pengingat check-in sedekah harian',
              importance: Importance.high,
              priority: Priority.high,
              icon: 'ic_stat_notify',
              color: _emerald,
              actions: [
                AndroidNotificationAction(
                  kActionSedekahDone,
                  'Sudah sedekah',
                  showsUserInterface: true,
                  cancelNotification: true,
                ),
              ],
            ),
          ),
        );
      }
    }
  }
}
