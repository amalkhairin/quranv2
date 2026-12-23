import 'dart:io';

import 'package:alquran/features/bookmark/bookmark_store.dart';
import 'package:alquran/features/stabilo/stabilo_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  Future<String> freshDir() async {
    final dir = Directory.systemTemp.createTempSync('db_stabilo').path;
    await databaseFactory.setDatabasesPath(dir);
    return dir;
  }

  Future<void> closeUserDb(String dir) async {
    final db = await openDatabase(p.join(dir, 'user.db'));
    await db.close();
  }

  test('warnai, ganti warna, hapus dan batal, urutan, saring per koleksi, tersimpan', () async {
    final dir = await freshDir();
    final store = await StabiloStore.open();
    expect(store.count, 0);

    await store.mark(2, 255, StabiloColor.yellow);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await store.mark(1, 5, StabiloColor.green);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await store.mark(94, 5, StabiloColor.yellow);
    expect(store.colorOf(2, 255), StabiloColor.yellow);
    expect(store.colorOf(2, 256), isNull);
    expect(store.countOf(StabiloColor.yellow), 2);

    // Satu ayat satu warna: ganti warna, bukan menambah.
    await store.mark(2, 255, StabiloColor.blue);
    expect(store.count, 3);
    expect(store.colorOf(2, 255), StabiloColor.blue);
    expect(store.countOf(StabiloColor.yellow), 1);

    String keys(List<StabiloMark> l) => l.map((m) => '${m.surah}:${m.ayah}').join(' ');
    expect(keys(store.sorted(StabiloOrder.newest)), '2:255 94:5 1:5');
    expect(keys(store.sorted(StabiloOrder.mushaf)), '1:5 2:255 94:5');
    expect(keys(store.sorted(StabiloOrder.mushaf, only: StabiloColor.yellow)), '94:5');

    // Hapus lalu batal: kembali dengan warna dan waktu aslinya.
    final removed = await store.remove(1, 5);
    expect(store.colorOf(1, 5), isNull);
    expect(await store.remove(1, 5), isNull);
    await store.restore(removed!);
    expect(store.colorOf(1, 5), StabiloColor.green);

    await closeUserDb(dir);
    final reopened = await StabiloStore.open();
    expect(keys(reopened.sorted(StabiloOrder.mushaf)), '1:5 2:255 94:5');
    expect(reopened.colorOf(2, 255), StabiloColor.blue);
    expect(reopened.sorted(StabiloOrder.mushaf).first.createdAt, removed.createdAt);
    await closeUserDb(dir);
  });

  test('nama koleksi: dirapikan, dibatasi panjangnya, kosong kembali ke bawaan, tersimpan', () async {
    final dir = await freshDir();
    final store = await StabiloStore.open();
    expect(store.nameOf(StabiloColor.green), 'Untuk dihafal');

    await store.rename(StabiloColor.green, '  Hafalan   juz 30 ');
    expect(store.nameOf(StabiloColor.green), 'Hafalan juz 30');
    await store.rename(StabiloColor.pink, 'x' * 50);
    expect(store.nameOf(StabiloColor.pink).length, StabiloStore.maxNameLength);

    await closeUserDb(dir);
    final reopened = await StabiloStore.open();
    expect(reopened.nameOf(StabiloColor.green), 'Hafalan juz 30');
    await reopened.rename(StabiloColor.green, '   ');
    expect(reopened.nameOf(StabiloColor.green), 'Untuk dihafal');
    await closeUserDb(dir);
    expect((await StabiloStore.open()).nameOf(StabiloColor.green), 'Untuk dihafal');
    await closeUserDb(dir);
  });

  test('user.db versi 2 (bookmark) diperbarui tanpa menghapus bookmark', () async {
    final dir = await freshDir();
    final old = await openDatabase(
      p.join(dir, 'user.db'),
      version: 2,
      onCreate: (db, _) async {
        await db.execute('CREATE TABLE sedekah_checkin(tanggal TEXT PRIMARY KEY, dibuat_pada INTEGER NOT NULL)');
        await db.execute('CREATE TABLE sedekah_milestone(hari INTEGER PRIMARY KEY, dirayakan_pada INTEGER NOT NULL)');
        await db.execute('CREATE TABLE bookmark(surah INTEGER NOT NULL, ayah INTEGER NOT NULL, dibuat_pada INTEGER NOT NULL, PRIMARY KEY (surah, ayah))');
        await db.insert('bookmark', {'surah': 18, 'ayah': 10, 'dibuat_pada': 1});
      },
    );
    await old.close();

    final stabilo = await StabiloStore.open();
    final bookmarks = await BookmarkStore.open();
    expect(bookmarks.contains(18, 10), isTrue);
    expect(stabilo.count, 0);
    await stabilo.mark(18, 10, StabiloColor.purple);
    expect(stabilo.colorOf(18, 10), StabiloColor.purple);
    await closeUserDb(dir);
  });

  test('id warna unik dan tetap (disimpan di database)', () {
    expect(StabiloColor.values.map((c) => c.id).toList(), [1, 2, 3, 4, 5]);
    expect(StabiloColor.fromId(3), StabiloColor.blue);
    expect(StabiloColor.fromId(9), isNull);
  });
}
