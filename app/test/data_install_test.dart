import 'dart:convert';
import 'dart:io';

import 'package:alquran/data/quran_database.dart';
import 'package:alquran/data/quran_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' show Sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Uji impor data dari aset asli ke SQLite, lalu kueri yang dipakai aplikasi.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late QuranDatabase database;
  late QuranRepository repo;

  setUpAll(() async {
    // Folder database sendiri supaya tidak bentrok dengan file test lain yang berjalan bersamaan.
    await databaseFactory.setDatabasesPath(Directory.systemTemp.createTempSync('db_install').path);
    final path = p.join(await getDatabasesPath(), 'quran.db');
    if (File(path).existsSync()) File(path).deleteSync();
    database = await QuranDatabase.open();
    expect(await database.installedVersion(), isNull);

    final progress = await database.install().toList();
    expect(progress.last.step, InstallStep.done);
    expect(progress.last.fraction, 1.0);
    // Progres selalu naik.
    for (var i = 1; i < progress.length; i++) {
      expect(progress[i].fraction, greaterThanOrEqualTo(progress[i - 1].fraction));
    }
    repo = QuranRepository(database);
    await repo.loadBasics();
  });

  test('versi data tercatat dan sama dengan aset', () async {
    expect(await database.installedVersion(), await QuranDatabase.bundledVersion());
  });

  test('jumlah surat, juz, qari, dan doa lengkap', () async {
    expect(repo.surahs.length, 114);
    expect(repo.juzList.length, 30);
    expect(repo.qaris.length, 6);
    expect((await repo.doa()).length, 227);
    expect(repo.surah(2).latin, 'Al-Baqarah');
    expect(repo.surah(1).preBismillah, isFalse);
    expect(repo.surah(9).preBismillah, isFalse);
    expect(repo.surah(2).preBismillah, isTrue);
  });

  test('ayat per surat dan per juz', () async {
    final fatihah = await repo.ayatOfSurah(1);
    expect(fatihah.length, 7);
    expect(fatihah.first.translationId, 'Dengan nama Allah Yang Maha Pengasih, Maha Penyayang.');
    expect(fatihah.first.arabic.startsWith('﻿'), isFalse);
    expect((await repo.ayatOfSurah(2)).length, 286);
    final juz30 = await repo.ayatOfJuz(30);
    expect(juz30.length, 564);
    expect(juz30.first.surah, 78);
    final sajda = (await repo.ayatOfSurah(32)).where((a) => a.sajda > 0).toList();
    expect(sajda.map((a) => a.number), [15]);
  });

  test('tafsir ringkas dan lengkap tersedia', () async {
    final t = await repo.tafsir(2, 1);
    expect(t.short, isNotEmpty);
    expect(t.long.length, greaterThan(4000));
  });

  test('tafsir tersimpan terkompresi dan isinya sama persis dengan aset', () async {
    final type = await database.db.rawQuery('SELECT DISTINCT typeof(tafsir_short) t1, typeof(tafsir_long) t2 FROM ayah');
    expect(type, [
      {'t1': 'blob', 't2': 'blob'},
    ]);
    for (final n in [1, 2, 114]) {
      final json = jsonDecode(File('assets/data/surah/${n.toString().padLeft(3, '0')}.json').readAsStringSync()) as Map<String, dynamic>;
      for (final a in (json['ayat'] as List).cast<Map<String, dynamic>>()) {
        final t = await repo.tafsir(n, a['a'] as int);
        expect(t.short, a['ts'], reason: '$n:${a['a']}');
        expect(t.long, a['tl'], reason: '$n:${a['a']}');
      }
    }
    expect(unpackText('teks biasa'), 'teks biasa');
    expect(unpackText(packText('Ṣalāh ٱلْحَمْدُ')), 'Ṣalāh ٱلْحَمْدُ');
  });

  test('database lama (skema 1) dibuang lalu diimpor ulang', () async {
    final dir = Directory.systemTemp.createTempSync('db_upgrade').path;
    await databaseFactory.setDatabasesPath(dir);
    final old = await openDatabase(
      p.join(dir, 'quran.db'),
      version: 1,
      onCreate: (db, _) async {
        await db.execute('CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)');
        await db.execute('CREATE TABLE ayah(id INTEGER PRIMARY KEY, tafsir_long TEXT NOT NULL)');
        await db.insert('meta', {'key': 'data_version', 'value': '1'});
      },
    );
    await old.close();
    final upgraded = await QuranDatabase.open();
    expect(await upgraded.installedVersion(), isNull);
    final cols = (await upgraded.db.rawQuery('PRAGMA table_info(ayah)')).map((r) => r['name']).toList();
    expect(cols, contains('tafsir_short'));
    await upgraded.db.close();
  });

  test('ambil beberapa ayat sekaligus untuk daftar bookmark', () async {
    final ayat = await repo.ayatByRefs([(18, 10), (2, 255), (1, 7), (2, 255)]);
    expect(ayat.map((a) => '${a.surah}:${a.number}'), ['1:7', '2:255', '18:10']);
    expect(ayat[1].translationId, contains('Allah'));
    expect(await repo.ayatByRefs(const []), isEmpty);
  });

  test('URL audio sesuai pola equran.id', () {
    expect(repo.qari('05').ayahUrl(1, 1), 'https://cdn.equran.id/audio-partial/Misyari-Rasyid-Al-Afasi/001001.mp3');
    expect(repo.qari('01').ayahUrl(114, 6), 'https://cdn.equran.id/audio-partial/Abdullah-Al-Juhany/114006.mp3');
  });

  test('cari surat', () {
    expect(repo.searchSurah('kahf').map((s) => s.number), [18]);
    expect(repo.searchSurah('al baqarah').map((s) => s.number), [2]);
    expect(repo.searchSurah('36').map((s) => s.number), [36]);
    expect(repo.searchSurah('الملك').map((s) => s.number), [67]);
    expect(repo.searchSurah('xyzxyz'), isEmpty);
  });

  test('cari ayat: terjemahan, latin, Arab', () async {
    final lurus = await repo.searchAyat('jalan yang lurus');
    expect(lurus.any((h) => h.surah == 1 && h.ayah == 6), isTrue);

    final latin = await repo.searchAyat('alhamdulillahi rabbil');
    expect(latin.any((h) => h.surah == 1 && h.ayah == 2), isTrue);

    final kursi = await repo.searchAyat('الحي القيوم');
    expect(kursi.any((h) => h.surah == 2 && h.ayah == 255), isTrue);

    final english = await repo.searchAyat('straight path');
    expect(english.any((h) => h.surah == 1 && h.ayah == 6), isTrue);

    final paged = await repo.searchAyat('allah', limit: 50);
    final next = await repo.searchAyat('allah', limit: 50, offset: 50);
    expect(paged.length, 50);
    expect(next.first.surah * 1000 + next.first.ayah, greaterThan(paged.last.surah * 1000 + paged.last.ayah));

    expect(await repo.searchAyat('100%_'), isEmpty);
  });

  test('impor ulang tidak menggandakan data', () async {
    await database.install().drain<void>();
    expect(Sqflite.firstIntValue(await database.db.rawQuery('SELECT COUNT(*) FROM ayah')), 6236);
    expect(Sqflite.firstIntValue(await database.db.rawQuery('SELECT COUNT(*) FROM doa')), 227);
  });
}
