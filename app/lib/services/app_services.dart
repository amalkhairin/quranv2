import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/quran_database.dart';
import '../data/quran_repository.dart';
import '../features/audio/audio_controller.dart';
import '../features/audio/download_manager.dart';
import '../features/bookmark/bookmark_store.dart';
import '../features/sedekah/sedekah_store.dart';
import '../features/settings/settings_store.dart';
import '../features/stabilo/stabilo_store.dart';
import '../features/tajweed/tajweed.dart';
import 'notification_health.dart';
import 'notification_service.dart';
import 'prayer_widget.dart';

/// Semua service aplikasi, dibuat sekali di main().
class AppServices {
  late final SettingsStore settings;
  late final QuranDatabase database;
  late final QuranRepository repo;
  late final SedekahStore sedekah;
  late final BookmarkStore bookmarks;
  late final StabiloStore stabilo;
  final TajweedRepository tajweed = TajweedRepository();
  final DownloadManager downloads = DownloadManager();
  late final AudioController audio;

  Future<void> init() async {
    settings = await SettingsStore.load();
    database = await QuranDatabase.open();
    repo = QuranRepository(database);
    sedekah = await SedekahStore.open();
    bookmarks = await BookmarkStore.open();
    stabilo = await StabiloStore.open();
    await downloads.init();
    audio = AudioController();
    sedekah.onChanged = () => unawaited(rescheduleSedekah());
  }

  /// Untuk widget test: service dibuat tanpa plugin path_provider.
  @visibleForTesting
  void initWith({
    required SettingsStore settings,
    required QuranDatabase database,
    required SedekahStore sedekah,
    required BookmarkStore bookmarks,
    required StabiloStore stabilo,
  }) {
    this.settings = settings;
    this.bookmarks = bookmarks;
    this.stabilo = stabilo;
    this.database = database;
    repo = QuranRepository(database);
    this.sedekah = sedekah;
    audio = AudioController();
    sedekah.onChanged = () => unawaited(rescheduleSedekah());
  }

  /// Benar kalau data Al-Quran sudah terpasang dan versinya sama dengan aset.
  Future<bool> dataReady() async {
    final installed = await database.installedVersion();
    if (installed == null) return false;
    return installed == await QuranDatabase.bundledVersion();
  }

  /// Jadwal adzan dan widget layar utama dibuat ulang bersama, karena keduanya
  /// bergantung pada lokasi dan jadwal sholat yang sama.
  Future<void> rescheduleAdzan() async {
    try {
      await NotificationService.instance.scheduleAdzan(settings);
    } catch (_) {
      // Penjadwalan gagal (misalnya izin dicabut) tidak boleh menghentikan aplikasi.
    }
    await PrayerWidget.sync(settings);
  }

  Future<void> rescheduleSedekah() async {
    try {
      await NotificationService.instance.scheduleSedekah(settings, sedekah.stats);
    } catch (_) {}
  }

  Future<void> rescheduleAll() async {
    await rescheduleAdzan();
    await rescheduleSedekah();
  }

  /// Kondisi izin notifikasi terakhir yang diketahui (null = belum diperiksa).
  final ValueNotifier<NotificationHealth?> health = ValueNotifier(null);

  /// Periksa ulang izin. Kalau izin notifikasi atau alarm tepat waktu berubah
  /// (misalnya baru diizinkan di pengaturan), jadwal langsung dibuat ulang
  /// supaya memakai mode yang benar.
  Future<NotificationHealth> refreshHealth() async {
    final next = await NotificationHealth.check();
    final prev = health.value;
    health.value = next;
    if (prev != null && (prev.exactAlarms != next.exactAlarms || prev.notifications != next.notifications)) {
      await rescheduleAll();
    }
    return next;
  }
}
