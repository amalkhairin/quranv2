import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Database data pengguna (sedekah, bookmark). Terpisah dari quran.db supaya
/// tidak ikut terhapus saat data Al-Quran diimpor ulang.
///
/// Versi:
/// 1. sedekah_checkin, sedekah_milestone
/// 2. bookmark
/// 3. stabilo, stabilo_label
///
/// sqflite membuka satu instance per path, jadi semua store memakai koneksi yang sama.
Future<Database> openUserDatabase() async {
  final path = p.join(await getDatabasesPath(), 'user.db');
  return openDatabase(
    path,
    version: 3,
    onCreate: (db, _) async {
      await _v1(db);
      await _v2(db);
      await _v3(db);
    },
    onUpgrade: (db, oldVersion, _) async {
      if (oldVersion < 2) await _v2(db);
      if (oldVersion < 3) await _v3(db);
    },
  );
}

Future<void> _v1(Database db) async {
  await db.execute('CREATE TABLE sedekah_checkin(tanggal TEXT PRIMARY KEY, dibuat_pada INTEGER NOT NULL)');
  await db.execute('CREATE TABLE sedekah_milestone(hari INTEGER PRIMARY KEY, dirayakan_pada INTEGER NOT NULL)');
}

Future<void> _v2(Database db) async {
  await db.execute('''CREATE TABLE IF NOT EXISTS bookmark(
      surah INTEGER NOT NULL, ayah INTEGER NOT NULL, dibuat_pada INTEGER NOT NULL,
      PRIMARY KEY (surah, ayah))''');
}

Future<void> _v3(Database db) async {
  await db.execute('''CREATE TABLE IF NOT EXISTS stabilo(
      surah INTEGER NOT NULL, ayah INTEGER NOT NULL, warna INTEGER NOT NULL, dibuat_pada INTEGER NOT NULL,
      PRIMARY KEY (surah, ayah))''');
  await db.execute('CREATE TABLE IF NOT EXISTS stabilo_label(warna INTEGER PRIMARY KEY, nama TEXT NOT NULL)');
}
