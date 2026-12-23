import 'dart:io';

import 'package:alquran/app.dart';
import 'package:alquran/data/quran_database.dart';
import 'package:alquran/features/home/home_tab.dart';
import 'package:alquran/features/prayer/prayer_widget_sheet.dart';
import 'package:alquran/features/reader/reader_page.dart';
import 'package:alquran/features/search/search_page.dart';
import 'package:alquran/features/bookmark/bookmark_store.dart';
import 'package:alquran/features/sedekah/sedekah_store.dart';
import 'package:alquran/features/settings/settings_store.dart';
import 'package:alquran/features/share/share_card.dart';
import 'package:alquran/features/share/share_page.dart';
import 'package:alquran/features/shell/main_shell.dart';
import 'package:alquran/features/stabilo/stabilo_store.dart';
import 'package:alquran/features/stabilo/stabilo_widgets.dart';
import 'package:alquran/features/tajweed/tajweed.dart';
import 'package:alquran/features/splash/setup_page.dart';
import 'package:alquran/services/app_services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Uji alur aplikasi lengkap: splash, penyiapan data pertama kali, beranda,
/// pencarian, halaman baca, tab lain, dan check-in sedekah.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  // Muat font asli supaya ukuran teks di test sama dengan di HP.
  setUpAll(() async {
    // Folder database sendiri supaya tidak bentrok dengan file test lain yang berjalan bersamaan.
    await databaseFactory.setDatabasesPath(Directory.systemTemp.createTempSync('db_flow').path);
    final jakarta = FontLoader('PlusJakartaSans');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      jakarta.addFont(rootBundle.load('assets/fonts/PlusJakartaSans-$w.ttf'));
    }
    await jakarta.load();
    final amiri = FontLoader('AmiriQuran')..addFont(rootBundle.load('assets/fonts/AmiriQuran-Regular.ttf'));
    await amiri.load();
  });

  void step(String s) => debugPrint('LANGKAH: $s');

  Future<AppServices> freshServices({bool wipe = true}) async {
    final dir = await getDatabasesPath();
    if (wipe) {
      for (final name in ['quran.db', 'user.db']) {
        final f = File(p.join(dir, name));
        if (f.existsSync()) f.deleteSync();
      }
      SharedPreferences.setMockInitialValues({});
    }
    final services = AppServices();
    services.initWith(
      settings: await SettingsStore.load(),
      database: await QuranDatabase.open(),
      sedekah: await SedekahStore.open(),
      bookmarks: await BookmarkStore.open(),
      stabilo: await StabiloStore.open(),
    );
    await services.downloads.init(root: Directory.systemTemp.createTempSync('audio'));
    return services;
  }

  /// Pump beberapa frame tanpa menunggu animasi berulang selesai.
  Future<void> settle(WidgetTester tester, [int frames = 12]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> waitFor(WidgetTester tester, Finder finder, {int maxSeconds = 60}) async {
    for (var i = 0; i < maxSeconds * 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
      if (finder.evaluate().isNotEmpty) return;
    }
    final texts = find.byType(Text).evaluate().map((e) => (e.widget as Text).data).whereType<String>().join(' | ');
    fail('Tidak ditemukan: $finder\nTeks di layar: $texts');
  }

  /// Gulir halaman yang sedang tampil sampai [f] terlihat (seperti pengguna menggulir).
  /// Gulir ke bawah dulu; kalau sudah mentok, gulir ke atas.
  Future<void> reveal(WidgetTester tester, Finder f) async {
    final scrollables = find.byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical);
    var dir = -1.0;
    for (var i = 0; i < 200 && f.evaluate().isEmpty; i++) {
      final count = scrollables.evaluate().length;
      if (count == 0) fail('Tidak ada area gulir vertikal saat mencari $f');
      final target = scrollables.last;
      final pos = tester.state<ScrollableState>(target).position;
      if (dir < 0 && pos.pixels >= pos.maxScrollExtent - 1) dir = 1;
      if (dir > 0 && pos.pixels <= pos.minScrollExtent + 1) fail('Tidak ketemu setelah menggulir: $f');
      await tester.drag(target, Offset(0, 250 * dir));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(f, findsWidgets);
    await tester.ensureVisible(f.first);
    await settle(tester, 4);
  }

  Future<void> tapShown(WidgetTester tester, Finder f) async {
    await reveal(tester, f);
    await tester.tap(f.first);
  }

  testWidgets('install pertama sampai memakai semua fitur utama', (tester) async {
    // --dart-define=SMALL=true: HP kecil 360x640 dp dengan font sistem 1,3x.
    const small = bool.fromEnvironment('SMALL');
    tester.view.physicalSize = small ? const Size(720, 1280) : const Size(1080, 2340);
    tester.view.devicePixelRatio = small ? 2 : 3;
    if (small) tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    WidgetController.hitTestWarningShouldBeFatal = true;
    step('splash');
    final services = (await tester.runAsync(freshServices))!;
    await tester.pumpWidget(QuranApp(services: services));
    expect(find.text('Al-Quran'), findsOneWidget);

    step('penyiapan data');
    await waitFor(tester, find.byType(SetupPage));
    expect(find.text('Menyiapkan Al-Quran'), findsOneWidget);

    await waitFor(tester, find.byType(MainShell), maxSeconds: 120);
    await settle(tester);
    expect(find.byType(HomeTab), findsOneWidget);
    await reveal(tester, find.text('Al-Baqarah'));
    await reveal(tester, find.text('Streak sedekah'));

    step('check-in');
    // Check-in sedekah pertama memicu milestone 1 hari.
    await tapShown(tester, find.text('Sudah sedekah hari ini'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    expect(find.text('Alhamdulillah'), findsOneWidget);
    expect(find.text('CHECK-IN PERTAMA'), findsOneWidget);
    await tapShown(tester, find.text('Alhamdulillah'));
    await settle(tester);
    expect(find.text('Tercatat hari ini'), findsOneWidget);
    expect(services.sedekah.stats.current, 1);

    step('riwayat');
    // Riwayat sedekah.
    await tapShown(tester, find.text('Riwayat'));
    await settle(tester);
    expect(find.text('Riwayat sedekah'), findsOneWidget);
    Navigator.of(tester.element(find.byType(BottomSheet).last)).pop();
    await settle(tester);

    step('juz');
    // Tab Juz.
    await tapShown(tester, find.text('Juz'));
    await settle(tester);
    await reveal(tester, find.text('Juz 1'));
    await tapShown(tester, find.text('Surat'));
    await settle(tester);

    step('cari');
    // Pencarian.
    await tapShown(tester, find.text('Cari surat, terjemahan, atau 2:255'));
    await settle(tester);
    expect(find.byType(SearchPage), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'kahf');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await settle(tester);
    expect(find.text('Al-Kahf'), findsWidgets);

    step('cari 2:255');
    await tester.enterText(find.byType(TextField), '2:255');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await settle(tester);
    expect(find.text('Buka Al-Baqarah ayat 255'), findsOneWidget);
    await tester.tap(find.text('Buka Al-Baqarah ayat 255'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await settle(tester, 20);
    expect(find.byType(ReaderPage), findsOneWidget);
    await waitFor(tester, find.byType(AyahCard));
    await settle(tester);

    step('tafsir');
    // Tafsir ayat yang terlihat.
    await tester.tap(find.byTooltip('Tafsir').first);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    expect(find.text('Ringkas'), findsOneWidget);
    await tester.tap(find.text('Lengkap'));
    await settle(tester);
    Navigator.of(tester.element(find.byType(BottomSheet).last)).pop();
    await settle(tester);

    step('bookmark dan menu ayat');
    await tester.tap(find.byTooltip('Bookmark ayat 255'));
    await settle(tester);
    expect(services.bookmarks.contains(2, 255), isTrue);
    expect(find.byTooltip('Hapus bookmark ayat 255'), findsOneWidget);
    // Ayat 255 terbuka di atas layar, jadi otomatis tercatat terakhir dibaca.
    await tester.pump(const Duration(milliseconds: 700));
    expect(services.settings.lastRead?.ayah, 255);
    expect(find.text('Terakhir dibaca'), findsWidgets);
    await tester.tap(find.byTooltip('Menu ayat 255'));
    await settle(tester);
    expect(find.text('Tandai terakhir dibaca'), findsNothing);
    await tester.tap(find.text('Salin ayat'));
    await settle(tester);
    // Kalau terakhir dibaca ada di ayat lain, menu ayat bisa menandai ulang.
    await services.settings.setLastRead(2, 1);
    await tester.pump();
    await tester.tap(find.byTooltip('Menu ayat 255'));
    await settle(tester);
    await tester.tap(find.text('Tandai terakhir dibaca'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(services.settings.lastRead?.ayah, 255);
    await settle(tester);

    step('bagikan sebagai gambar');
    await tester.tap(find.byTooltip('Menu ayat 255'));
    await settle(tester);
    await tester.tap(find.text('Bagikan sebagai gambar'));
    await settle(tester);
    expect(find.byType(ShareAyahPage), findsOneWidget);
    expect(find.byType(AyahShareCard), findsOneWidget);
    expect(find.text('AL-BAQARAH'), findsOneWidget);
    expect(find.text('2 : 255'), findsOneWidget);
    expect(find.text('Bagikan gambar'), findsOneWidget);
    // Ganti format dan sembunyikan terjemahan: kartu ikut berubah.
    await tester.tap(find.text('Persegi'));
    await settle(tester, 4);
    expect(tester.widget<AyahShareCard>(find.byType(AyahShareCard)).format, ShareFormat.square);
    await tester.tap(find.text('Tampilkan terjemahan'));
    await settle(tester, 4);
    expect(tester.widget<AyahShareCard>(find.byType(AyahShareCard)).translation, isNull);
    await tester.tap(find.text('Story'));
    await tester.tap(find.text('Tampilkan terjemahan'));
    await settle(tester, 4);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.byType(ShareAyahPage), findsNothing);

    step('stabilo');
    await tester.tap(find.byTooltip('Menu ayat 255'));
    await settle(tester);
    await tester.tap(find.text('Stabilo ayat'));
    await settle(tester);
    expect(find.text('Al-Baqarah · Ayat 255'), findsOneWidget);
    await tester.tap(find.text('Penyemangat'));
    await settle(tester);
    expect(services.stabilo.colorOf(2, 255), StabiloColor.yellow);
    // Kartu ayat menampilkan nama koleksinya; tekan lama kartu membuka pilihan warna lagi.
    expect(find.text('Penyemangat'), findsOneWidget);
    await tester.longPress(find.text('Penyemangat'));
    await settle(tester);
    expect(find.text('Hapus stabilo'), findsOneWidget);
    await tester.tap(find.text('Untuk dihafal'));
    await settle(tester);
    expect(services.stabilo.colorOf(2, 255), StabiloColor.green);
    expect(find.text('Untuk dihafal'), findsOneWidget);

    step('tajwid');
    await tester.ensureVisible(find.text('Tajwid'));
    await settle(tester, 4);
    await tester.tap(find.text('Tajwid'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await settle(tester);
    expect(services.settings.showTajweed, isTrue);
    await waitFor(tester, find.byType(TajweedText));
    await tester.ensureVisible(find.text('Warna tajwid'));
    await settle(tester, 4);
    await tester.tap(find.text('Warna tajwid'));
    await settle(tester);
    expect(find.text('Warna tajwid'), findsWidgets);
    await reveal(tester, find.text('Mad lazim'));
    await reveal(tester, find.text('Idgham mutaqaribain'));
    Navigator.of(tester.element(find.byType(BottomSheet).last)).pop();
    await settle(tester);

    step('english');
    // Tampilan: nyalakan terjemahan Inggris.
    await tester.tap(find.text('English'));
    await settle(tester);
    expect(services.settings.showEnglish, isTrue);

    step('surat berikutnya dan sebelumnya');
    final ali = services.repo.surah(3).latin;
    await tester.tap(find.byTooltip('Surat berikutnya: $ali'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await settle(tester, 20);
    await waitFor(tester, find.byType(AyahCard));
    expect(find.text(ali), findsWidgets);
    await tester.tap(find.byTooltip('Surat sebelumnya: Al-Baqarah'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await settle(tester, 20);
    await tester.tap(find.byTooltip('Surat sebelumnya: Al-Fatihah'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await settle(tester, 20);
    await waitFor(tester, find.byType(AyahCard));
    expect(find.byTooltip('Surat sebelumnya'), findsOneWidget);

    step('terakhir dibaca di akhir surat');
    // Gulir Al-Fatihah sampai mentok: yang tersimpan ayat 7.
    for (var i = 0; i < 4; i++) {
      await tester.dragFrom(tester.getCenter(find.byType(ScrollablePositionedList)), const Offset(0, -900));
      await settle(tester);
    }
    await tester.pump(const Duration(milliseconds: 700));
    expect(services.settings.lastRead?.surah, 1);
    expect(services.settings.lastRead?.ayah, 7);
    expect(find.text('Lanjut ke Al-Baqarah'), findsOneWidget);
    await tester.tap(find.text('Lanjut ke Al-Baqarah'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await settle(tester, 20);
    await waitFor(tester, find.byType(AyahCard));
    expect(find.byTooltip('Surat sebelumnya: Al-Fatihah'), findsOneWidget);

    step('kembali');
    // Kembali ke beranda.
    await tester.tap(find.byTooltip('Kembali').last);
    await settle(tester);
    await tester.tap(find.byTooltip('Kembali').last);
    await settle(tester);
    expect(find.byType(HomeTab), findsOneWidget);
    await reveal(tester, find.text('Terakhir dibaca'));

    step('tab bookmark');
    await reveal(tester, find.text('Bookmark (1)'));
    await tapShown(tester, find.text('Bookmark (1)'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    await reveal(tester, find.text('Al-Baqarah · Ayat 255'));
    expect(find.text('1 ayat disimpan'), findsOneWidget);
    await tapShown(tester, find.byTooltip('Hapus bookmark Al-Baqarah ayat 255'));
    await settle(tester);
    expect(services.bookmarks.count, 0);
    expect(find.text('Belum ada bookmark'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await settle(tester);
    expect(services.bookmarks.contains(2, 255), isTrue);
    await reveal(tester, find.text('Al-Baqarah · Ayat 255'));
    await tapShown(tester, find.text('Al-Baqarah · Ayat 255'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await settle(tester, 20);
    await waitFor(tester, find.byType(AyahCard));
    expect(find.byTooltip('Hapus bookmark ayat 255'), findsOneWidget);
    await tester.tap(find.byTooltip('Kembali').last);
    await settle(tester);
    await reveal(tester, find.text('Surat'));
    await tapShown(tester, find.text('Surat'));
    await settle(tester);

    step('tab sholat');
    // Tab Sholat, Doa, Lainnya lewat navigasi notch.
    await tester.tap(find.bySemanticsLabel('Sholat'));
    await settle(tester);
    expect(find.text('Jadwal Sholat'), findsOneWidget);
    await reveal(tester, find.textContaining('Arah kiblat'));
    await reveal(tester, find.text('Jadwal sebulan'));

    step('tab doa');
    await tester.tap(find.bySemanticsLabel('Doa'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    expect(find.text('Doa Harian'), findsOneWidget);
    await waitFor(tester, find.text('Doa Sebelum Tidur 1'));
    await tapShown(tester, find.text('Doa Sebelum Tidur 1'));
    await settle(tester);
    await reveal(tester, find.text('Salin'));

    step('tab lainnya');
    await tester.tap(find.bySemanticsLabel('Lainnya'));
    await settle(tester);
    expect(find.text('Riwayat sedekah'), findsOneWidget);
    await reveal(tester, find.text('Bookmark'));
    expect(find.text('1 ayat disimpan'), findsOneWidget);

    step('koleksi stabilo');
    await tapShown(tester, find.text('Stabilo ayat'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    expect(find.byType(StabiloPage), findsOneWidget);
    await waitFor(tester, find.text('Al-Baqarah · Ayat 255'));
    expect(find.text('Untuk dihafal (1)'), findsOneWidget);
    await tester.tap(find.byType(BackButton).last);
    await settle(tester);
    await reveal(tester, find.text('Keandalan notifikasi'));
    await tapShown(tester, find.text('Keandalan notifikasi'));
    await settle(tester);
    await reveal(tester, find.text('Kirim notifikasi uji'));
    expect(find.text('Berjalan di latar belakang'), findsOneWidget);
    await tester.tap(find.byType(BackButton).last);
    await settle(tester);

    step('widget layar utama');
    await tapShown(tester, find.text('Widget layar utama'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await settle(tester, 6);
    expect(find.text('Widget jadwal sholat'), findsOneWidget);
    expect(find.byType(PrayerWidgetPreview), findsOneWidget);
    expect(find.textContaining('Menuju '), findsWidgets);
    expect(find.textContaining('Cara manual'), findsOneWidget);
    Navigator.of(tester.element(find.byType(BottomSheet).last)).pop();
    await settle(tester);
    await reveal(tester, find.text('Lisensi'));

    step('tema gelap');
    // Tema gelap tetap bisa dirender.
    await services.settings.setThemeMode(ThemeMode.dark);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Quran'));
    await settle(tester);
    await reveal(tester, find.text('Streak sedekah'));
  });
}
