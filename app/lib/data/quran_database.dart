import 'dart:convert';
import 'dart:io' show ZLibDecoder, ZLibEncoder;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../core/text/normalize.dart';

/// Database Al-Quran di HP. Isinya diimpor dari aset satu kali (lihat [install]),
/// lalu setiap pembukaan berikutnya langsung dibaca dari sini.
class QuranDatabase {
  QuranDatabase._(this.db);

  final Database db;

  /// 2: kolom tafsir disimpan terkompresi (deflate) untuk menghemat ruang.
  static const _schemaVersion = 2;

  static Future<QuranDatabase> open() async {
    final path = p.join(await getDatabasesPath(), 'quran.db');
    final db = await openDatabase(
      path,
      version: _schemaVersion,
      onCreate: (db, _) => _createSchema(db),
      // Skema berubah: buang tabel lama. Penanda versi ikut hilang,
      // sehingga data diimpor ulang satu kali.
      onUpgrade: (db, _, _) async {
        for (final table in ['meta', 'surah', 'ayah', 'juz', 'qari', 'doa']) {
          await db.execute('DROP TABLE IF EXISTS $table');
        }
        await _createSchema(db);
      },
    );
    return QuranDatabase._(db);
  }

  static Future<void> _createSchema(Database db) async {
    final batch = db.batch()
      ..execute('CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)')
      ..execute('''CREATE TABLE surah(
          n INTEGER PRIMARY KEY, ar TEXT NOT NULL, lt TEXT NOT NULL, lt_norm TEXT NOT NULL,
          arti TEXT NOT NULL, arti_en TEXT NOT NULL, rev TEXT NOT NULL, ayat INTEGER NOT NULL,
          deskripsi TEXT NOT NULL, pre_bismillah INTEGER NOT NULL)''')
      ..execute('''CREATE TABLE ayah(
          id INTEGER PRIMARY KEY, surah INTEGER NOT NULL, ayah INTEGER NOT NULL,
          juz INTEGER NOT NULL, page INTEGER NOT NULL, sajda INTEGER NOT NULL,
          ar TEXT NOT NULL, lt TEXT NOT NULL, tr_id TEXT NOT NULL, tr_en TEXT NOT NULL,
          tafsir_short BLOB NOT NULL, tafsir_long BLOB NOT NULL,
          ar_norm TEXT NOT NULL, lt_norm TEXT NOT NULL, id_norm TEXT NOT NULL, en_norm TEXT NOT NULL)''')
      ..execute('CREATE INDEX ayah_surah ON ayah(surah, ayah)')
      ..execute('CREATE INDEX ayah_juz ON ayah(juz)')
      ..execute('''CREATE TABLE juz(
          j INTEGER PRIMARY KEY, start_surah INTEGER NOT NULL, start_ayah INTEGER NOT NULL,
          end_surah INTEGER NOT NULL, end_ayah INTEGER NOT NULL, total INTEGER NOT NULL)''')
      ..execute('CREATE TABLE qari(id TEXT PRIMARY KEY, name TEXT NOT NULL, folder TEXT NOT NULL)')
      ..execute('''CREATE TABLE doa(
          id INTEGER PRIMARY KEY, grup TEXT NOT NULL, nama TEXT NOT NULL, ar TEXT NOT NULL,
          tr TEXT NOT NULL, idn TEXT NOT NULL, tentang TEXT NOT NULL, norm TEXT NOT NULL)''');
    await batch.commit(noResult: true);
  }

  /// Versi data yang sudah terpasang, atau null kalau belum pernah diimpor
  /// atau impor sebelumnya terputus.
  Future<int?> installedVersion() async {
    final rows = await db.query('meta', where: 'key = ?', whereArgs: ['data_version']);
    if (rows.isEmpty) return null;
    return int.tryParse(rows.first['value'] as String);
  }

  /// Versi data di dalam aset aplikasi.
  static Future<int> bundledVersion() async {
    final index = jsonDecode(await rootBundle.loadString('assets/data/index.json')) as Map<String, dynamic>;
    return index['version'] as int;
  }

  /// Impor seluruh data dari aset. Progres dilaporkan per surat.
  /// Penanda versi baru ditulis paling akhir, jadi kalau impor terputus
  /// (misalnya aplikasi ditutup), impor akan diulang pada pembukaan berikutnya.
  Stream<InstallProgress> install() async* {
    final index = jsonDecode(await rootBundle.loadString('assets/data/index.json')) as Map<String, dynamic>;
    final version = index['version'] as int;
    final surahList = (index['surah'] as List).cast<Map<String, dynamic>>();
    final totalAyat = index['totalAyat'] as int;

    await db.transaction((txn) async {
      for (final table in ['meta', 'surah', 'ayah', 'juz', 'qari', 'doa']) {
        await txn.delete(table);
      }
      final batch = txn.batch();
      for (final j in (index['juz'] as List).cast<Map<String, dynamic>>()) {
        batch.insert('juz', {
          'j': j['j'], 'start_surah': j['ss'], 'start_ayah': j['sa'],
          'end_surah': j['es'], 'end_ayah': j['ea'], 'total': j['t'],
        });
      }
      for (final q in (index['qari'] as List).cast<Map<String, dynamic>>()) {
        batch.insert('qari', {'id': q['id'], 'name': q['name'], 'folder': q['folder']});
      }
      await batch.commit(noResult: true);
    });

    var ayatDone = 0;
    yield InstallProgress(step: InstallStep.surah, done: 0, total: surahList.length, ayatDone: 0, ayatTotal: totalAyat, label: surahList.first['lt'] as String);

    for (var i = 0; i < surahList.length; i++) {
      final n = surahList[i]['n'] as int;
      final raw = await rootBundle.loadString('assets/data/surah/${n.toString().padLeft(3, '0')}.json');
      final s = raw.length > 200000
          ? await compute(_decodeSurah, raw)
          : _decodeSurah(raw);
      final ayat = (s['ayat'] as List).cast<Map<String, dynamic>>();

      await db.transaction((txn) async {
        final batch = txn.batch();
        batch.insert('surah', {
          'n': n,
          'ar': s['ar'],
          'lt': s['lt'],
          'lt_norm': normLoose(s['lt'] as String),
          'arti': s['arti'],
          'arti_en': s['artiEn'],
          'rev': s['rev'],
          'ayat': s['v'],
          'deskripsi': s['desc'],
          'pre_bismillah': s['pb'] == true ? 1 : 0,
        });
        for (final a in ayat) {
          final ar = a['ar'] as String;
          final lt = a['lt'] as String;
          final trId = a['id'] as String;
          final trEn = a['en'] as String;
          batch.insert('ayah', {
            'id': a['q'],
            'surah': n,
            'ayah': a['a'],
            'juz': a['j'],
            'page': a['p'],
            'sajda': a['sj'],
            'ar': ar,
            'lt': lt,
            'tr_id': trId,
            'tr_en': trEn,
            'tafsir_short': a['ts'],
            'tafsir_long': a['tl'],
            'ar_norm': normArabic(ar),
            'lt_norm': normLoose(lt),
            'id_norm': normWords(trId),
            'en_norm': normWords(trEn),
          });
        }
        await batch.commit(noResult: true);
      });

      ayatDone += ayat.length;
      final next = i + 1 < surahList.length ? surahList[i + 1]['lt'] as String : 'Doa harian';
      yield InstallProgress(step: InstallStep.surah, done: i + 1, total: surahList.length, ayatDone: ayatDone, ayatTotal: totalAyat, label: next);
    }

    final doaList = (jsonDecode(await rootBundle.loadString('assets/data/doa.json')) as List).cast<Map<String, dynamic>>();
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final d in doaList) {
        batch.insert('doa', {
          'id': d['id'],
          'grup': d['g'],
          'nama': d['nama'],
          'ar': d['ar'],
          'tr': d['tr'],
          'idn': d['idn'],
          'tentang': d['tentang'],
          'norm': normWords('${d['nama']} ${d['g']} ${d['idn']}'),
        });
      }
      await batch.commit(noResult: true);
    });
    yield InstallProgress(step: InstallStep.doa, done: surahList.length, total: surahList.length, ayatDone: ayatDone, ayatTotal: totalAyat, label: 'Doa harian');

    // Pastikan jumlahnya benar sebelum menandai selesai.
    final count = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM ayah')) ?? 0;
    if (count != totalAyat) {
      throw StateError('Jumlah ayat tidak sesuai: $count dari $totalAyat');
    }
    // Setelah impor ulang ada halaman kosong sisa data lama; kecilkan file-nya.
    final free = Sqflite.firstIntValue(await db.rawQuery('PRAGMA freelist_count')) ?? 0;
    if (free > 0) await db.execute('VACUUM');
    await db.insert('meta', {'key': 'data_version', 'value': '$version'}, conflictAlgorithm: ConflictAlgorithm.replace);
    yield InstallProgress(step: InstallStep.done, done: surahList.length, total: surahList.length, ayatDone: ayatDone, ayatTotal: totalAyat, label: 'Selesai');
  }
}

/// Parse JSON satu surat dan kompres tafsirnya (berjalan di isolate untuk surat besar).
Map<String, dynamic> _decodeSurah(String raw) {
  final s = jsonDecode(raw) as Map<String, dynamic>;
  for (final a in (s['ayat'] as List).cast<Map<String, dynamic>>()) {
    a['ts'] = packText(a['ts'] as String);
    a['tl'] = packText(a['tl'] as String);
  }
  return s;
}

final _encoder = ZLibEncoder(raw: true, level: 9);
final _decoder = ZLibDecoder(raw: true);

/// Teks panjang (tafsir) disimpan sebagai deflate mentah.
Uint8List packText(String text) => Uint8List.fromList(_encoder.convert(utf8.encode(text)));

/// Kebalikan [packText]. Tetap menerima teks biasa.
String unpackText(Object? value) {
  if (value == null) return '';
  if (value is String) return value;
  return utf8.decode(_decoder.convert(value as List<int>));
}

enum InstallStep { surah, doa, done }

class InstallProgress {
  const InstallProgress({
    required this.step,
    required this.done,
    required this.total,
    required this.ayatDone,
    required this.ayatTotal,
    required this.label,
  });

  final InstallStep step;
  final int done;
  final int total;
  final int ayatDone;
  final int ayatTotal;

  /// Nama surat yang sedang/akan diproses.
  final String label;

  double get fraction {
    // 95% untuk ayat, 5% sisanya untuk doa dan verifikasi.
    final ayat = ayatTotal == 0 ? 0.0 : ayatDone / ayatTotal;
    return switch (step) {
      InstallStep.surah => ayat * 0.95,
      InstallStep.doa => 0.98,
      InstallStep.done => 1.0,
    };
  }
}
