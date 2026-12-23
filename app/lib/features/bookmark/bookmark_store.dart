import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/user_database.dart';

/// Satu ayat yang disimpan pengguna.
@immutable
class Bookmark {
  const Bookmark({required this.surah, required this.ayah, required this.createdAt});
  final int surah;
  final int ayah;
  final DateTime createdAt;

  int get key => surah * 1000 + ayah;
}

enum BookmarkOrder { newest, mushaf }

/// Bookmark ayat, disimpan di user.db. Berbeda dengan "terakhir dibaca":
/// bisa banyak, dan hanya bertambah/berkurang atas pilihan pengguna.
class BookmarkStore extends ChangeNotifier {
  BookmarkStore._(this._db);

  final Database _db;
  final Map<int, Bookmark> _items = {};

  static Future<BookmarkStore> open() async {
    final store = BookmarkStore._(await openUserDatabase());
    await store._load();
    return store;
  }

  Future<void> _load() async {
    _items.clear();
    for (final r in await _db.query('bookmark')) {
      final b = Bookmark(surah: r['surah'] as int, ayah: r['ayah'] as int, createdAt: DateTime.fromMillisecondsSinceEpoch(r['dibuat_pada'] as int));
      _items[b.key] = b;
    }
  }

  int get count => _items.length;

  bool contains(int surah, int ayah) => _items.containsKey(surah * 1000 + ayah);

  List<Bookmark> sorted(BookmarkOrder order) {
    final list = _items.values.toList();
    switch (order) {
      case BookmarkOrder.newest:
        list.sort((a, b) {
          final c = b.createdAt.compareTo(a.createdAt);
          return c != 0 ? c : a.key.compareTo(b.key);
        });
      case BookmarkOrder.mushaf:
        list.sort((a, b) => a.key.compareTo(b.key));
    }
    return list;
  }

  /// Tambah kalau belum ada, hapus kalau sudah ada. Mengembalikan true kalau ditambahkan.
  Future<bool> toggle(int surah, int ayah) async {
    if (contains(surah, ayah)) {
      await remove(surah, ayah);
      return false;
    }
    await add(Bookmark(surah: surah, ayah: ayah, createdAt: DateTime.now()));
    return true;
  }

  /// Tambah (juga dipakai untuk membatalkan hapus, dengan waktu aslinya).
  /// Memori diperbarui dulu (UI langsung berubah), baru ditulis ke database.
  Future<void> add(Bookmark b) async {
    _items[b.key] = b;
    notifyListeners();
    await _db.insert('bookmark', {
      'surah': b.surah,
      'ayah': b.ayah,
      'dibuat_pada': b.createdAt.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Hapus dan kembalikan bookmark yang dihapus (untuk tombol Batal).
  Future<Bookmark?> remove(int surah, int ayah) async {
    final removed = _items.remove(surah * 1000 + ayah);
    notifyListeners();
    await _db.delete('bookmark', where: 'surah = ? AND ayah = ?', whereArgs: [surah, ayah]);
    return removed;
  }
}
