import '../core/text/normalize.dart';
import 'models.dart';
import 'quran_database.dart';

/// Akses data Al-Quran. Daftar surat, juz, dan qari dimuat sekali ke memori
/// setelah data terpasang ([loadBasics]); ayat dan tafsir dibaca saat dibutuhkan.
class QuranRepository {
  QuranRepository(this._database);

  final QuranDatabase _database;

  List<Surah> surahs = const [];
  List<Juz> juzList = const [];
  List<Qari> qaris = const [];
  List<Doa>? _doa;

  static const _ayahColumns = 'id, surah, ayah, juz, page, sajda, ar, lt, tr_id, tr_en';

  Future<void> loadBasics() async {
    final db = _database.db;
    surahs = (await db.query('surah', orderBy: 'n')).map(Surah.fromRow).toList(growable: false);
    juzList = (await db.query('juz', orderBy: 'j')).map(Juz.fromRow).toList(growable: false);
    qaris = (await db.query('qari', orderBy: 'id')).map(Qari.fromRow).toList(growable: false);
  }

  Surah surah(int number) => surahs[number - 1];

  Juz juz(int number) => juzList[number - 1];

  Qari qari(String id) => qaris.firstWhere((q) => q.id == id, orElse: () => qaris.first);

  Future<List<Ayah>> ayatOfSurah(int surah) async {
    final rows = await _database.db.rawQuery('SELECT $_ayahColumns FROM ayah WHERE surah = ? ORDER BY ayah', [surah]);
    return rows.map(Ayah.fromRow).toList(growable: false);
  }

  Future<List<Ayah>> ayatOfJuz(int juz) async {
    final rows = await _database.db.rawQuery('SELECT $_ayahColumns FROM ayah WHERE juz = ? ORDER BY id', [juz]);
    return rows.map(Ayah.fromRow).toList(growable: false);
  }

  Future<Ayah?> ayah(int surah, int number) async {
    final rows = await _database.db.rawQuery('SELECT $_ayahColumns FROM ayah WHERE surah = ? AND ayah = ?', [surah, number]);
    return rows.isEmpty ? null : Ayah.fromRow(rows.first);
  }

  /// Ayat-ayat tertentu sekaligus (untuk daftar bookmark), urut mushaf.
  Future<List<Ayah>> ayatByRefs(Iterable<(int surah, int ayah)> refs) async {
    final keys = {for (final r in refs) r.$1 * 1000 + r.$2}.toList();
    if (keys.isEmpty) return const [];
    final result = <Ayah>[];
    // Dipecah supaya jumlah parameter SQL tetap di bawah batas SQLite.
    for (var i = 0; i < keys.length; i += 500) {
      final chunk = keys.sublist(i, i + 500 > keys.length ? keys.length : i + 500);
      final marks = List.filled(chunk.length, '?').join(',');
      final rows = await _database.db.rawQuery(
          'SELECT $_ayahColumns FROM ayah WHERE surah * 1000 + ayah IN ($marks) ORDER BY id', chunk);
      result.addAll(rows.map(Ayah.fromRow));
    }
    return result;
  }

  Future<Tafsir> tafsir(int surah, int ayah) async {
    final rows = await _database.db.rawQuery(
        'SELECT tafsir_short, tafsir_long FROM ayah WHERE surah = ? AND ayah = ?', [surah, ayah]);
    final r = rows.first;
    return Tafsir(short: unpackText(r['tafsir_short']), long: unpackText(r['tafsir_long']));
  }

  Future<List<Doa>> doa() async {
    return _doa ??= (await _database.db.query('doa', orderBy: 'id')).map(Doa.fromRow).toList(growable: false);
  }

  /// Cari surat berdasarkan nama latin, arti, nama Arab, atau nomor.
  List<Surah> searchSurah(String query) {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final number = int.tryParse(q);
    if (number != null) {
      return number >= 1 && number <= 114 ? [surah(number)] : const [];
    }
    if (hasArabic(q)) {
      final nq = normArabic(q);
      return surahs.where((s) => normArabic(s.arabic).contains(nq)).toList();
    }
    final nq = normLoose(q);
    if (nq.isEmpty) return const [];
    return surahs.where((s) => normLoose(s.latin).contains(nq) || normLoose(s.meaning).contains(nq)).toList();
  }

  /// Cari ayat di teks Arab, latin, terjemahan Indonesia, dan Inggris.
  Future<List<AyahHit>> searchAyat(String query, {int limit = 50, int offset = 0}) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final db = _database.db;
    List<Map<String, Object?>> rows;
    if (hasArabic(q)) {
      final nq = normArabic(q);
      if (nq.isEmpty) return const [];
      rows = await db.rawQuery(
        "SELECT surah, ayah, tr_id FROM ayah WHERE ar_norm LIKE ? ESCAPE '\\' ORDER BY id LIMIT ? OFFSET ?",
        ['%${_escapeLike(nq)}%', limit, offset],
      );
    } else {
      final words = normWords(q);
      final loose = normLoose(q);
      if (words.isEmpty || loose.length < 2) return const [];
      rows = await db.rawQuery(
        "SELECT surah, ayah, tr_id FROM ayah "
        "WHERE id_norm LIKE ? ESCAPE '\\' OR en_norm LIKE ? ESCAPE '\\' OR lt_norm LIKE ? ESCAPE '\\' "
        'ORDER BY id LIMIT ? OFFSET ?',
        ['%${_escapeLike(words)}%', '%${_escapeLike(words)}%', '%${_escapeLike(loose)}%', limit, offset],
      );
    }
    return rows
        .map((r) => AyahHit(surah: r['surah'] as int, ayah: r['ayah'] as int, text: r['tr_id'] as String))
        .toList(growable: false);
  }

  static String _escapeLike(String s) =>
      s.replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_');
}
