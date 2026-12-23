import 'dart:io';

import 'package:alquran/features/bookmark/bookmark_store.dart';
import 'package:alquran/features/sedekah/sedekah_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  Future<String> freshDir() async {
    final dir = Directory.systemTemp.createTempSync('db_bookmark').path;
    await databaseFactory.setDatabasesPath(dir);
    return dir;
  }

  Future<void> closeUserDb(String dir) async {
    final db = await openDatabase(p.join(dir, 'user.db'));
    await db.close();
  }

  test('tambah, hapus, urutan, dan tersimpan setelah dibuka ulang', () async {
    final dir = await freshDir();
    final store = await BookmarkStore.open();
    expect(store.count, 0);

    expect(await store.toggle(2, 255), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(await store.toggle(1, 7), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(await store.toggle(18, 10), isTrue);
    expect(store.contains(2, 255), isTrue);
    expect(store.contains(2, 256), isFalse);

    // Terbaru dulu, atau urut mushaf.
    expect(store.sorted(BookmarkOrder.newest).map((b) => '${b.surah}:${b.ayah}'), ['18:10', '1:7', '2:255']);
    expect(store.sorted(BookmarkOrder.mushaf).map((b) => '${b.surah}:${b.ayah}'), ['1:7', '2:255', '18:10']);

    // Toggle kedua menghapus.
    expect(await store.toggle(1, 7), isFalse);
    expect(store.count, 2);

    // Hapus lalu batal: kembali dengan waktu aslinya.
    final before = store.sorted(BookmarkOrder.newest).last;
    final removed = await store.remove(2, 255);
    expect(store.contains(2, 255), isFalse);
    await store.add(removed!);
    expect(store.sorted(BookmarkOrder.newest).last.createdAt, before.createdAt);

    await closeUserDb(dir);
    final reopened = await BookmarkStore.open();
    expect(reopened.sorted(BookmarkOrder.mushaf).map((b) => '${b.surah}:${b.ayah}'), ['2:255', '18:10']);
    await closeUserDb(dir);
  });

  test('user.db versi lama (tanpa tabel bookmark) diperbarui tanpa menghapus data sedekah', () async {
    final dir = await freshDir();
    final old = await openDatabase(
      p.join(dir, 'user.db'),
      version: 1,
      onCreate: (db, _) async {
        await db.execute('CREATE TABLE sedekah_checkin(tanggal TEXT PRIMARY KEY, dibuat_pada INTEGER NOT NULL)');
        await db.execute('CREATE TABLE sedekah_milestone(hari INTEGER PRIMARY KEY, dirayakan_pada INTEGER NOT NULL)');
        final now = DateTime.now();
        final key = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        await db.insert('sedekah_checkin', {'tanggal': key, 'dibuat_pada': now.millisecondsSinceEpoch});
      },
    );
    await old.close();

    final sedekah = await SedekahStore.open();
    final bookmarks = await BookmarkStore.open();
    expect(sedekah.stats.current, 1);
    expect(sedekah.stats.doneToday, isTrue);
    expect(bookmarks.count, 0);
    expect(await bookmarks.toggle(36, 1), isTrue);
    await closeUserDb(dir);
  });
}
