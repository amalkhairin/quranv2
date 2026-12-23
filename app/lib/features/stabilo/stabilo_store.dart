import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/user_database.dart';

/// Warna stabilo. [id] disimpan di database, jadi jangan diubah.
/// Setiap warna sekaligus menjadi satu koleksi dengan nama yang bisa diganti.
enum StabiloColor {
  yellow(1, 'Kuning', 'Penyemangat', Color(0xFFF2C230), Color(0xFF8A6500), Color(0xFFF5CF5A)),
  green(2, 'Hijau', 'Untuk dihafal', Color(0xFF5CC98A), Color(0xFF1C7A47), Color(0xFF7ADBA2)),
  blue(3, 'Biru', 'Doa dan harapan', Color(0xFF55B9EE), Color(0xFF13668F), Color(0xFF7CCBF5)),
  pink(4, 'Merah muda', 'Renungan', Color(0xFFF08DB4), Color(0xFFA8326A), Color(0xFFF5A6C6)),
  purple(5, 'Ungu', 'Favorit', Color(0xFFAE97E0), Color(0xFF5E43A8), Color(0xFFC3B1EE));

  const StabiloColor(this.id, this.colorName, this.defaultName, this.base, this.strongLight, this.strongDark);
  final int id;

  /// Nama warnanya sendiri (untuk pembaca layar dan petunjuk).
  final String colorName;

  /// Nama koleksi bawaan sebelum diganti pengguna.
  final String defaultName;
  final Color base;
  final Color strongLight;
  final Color strongDark;

  /// Warna teks/ikon yang terbaca di atas permukaan.
  Color strong(Brightness b) => b == Brightness.dark ? strongDark : strongLight;

  /// Lapisan warna tipis (transparan).
  Color tint(Brightness b) => base.withValues(alpha: b == Brightness.dark ? 0.16 : 0.22);

  /// Latar kartu ayat yang distabilo: [tint] di atas warna permukaan (tidak transparan).
  Color fill(Brightness b, Color surface) => Color.alphaBlend(tint(b), surface);

  static StabiloColor? fromId(int id) {
    for (final c in values) {
      if (c.id == id) return c;
    }
    return null;
  }
}

@immutable
class StabiloMark {
  const StabiloMark({required this.surah, required this.ayah, required this.color, required this.createdAt});
  final int surah;
  final int ayah;
  final StabiloColor color;
  final DateTime createdAt;

  int get key => surah * 1000 + ayah;
}

enum StabiloOrder { newest, mushaf }

/// Ayat yang diberi warna stabilo, disimpan di user.db. Satu ayat satu warna.
class StabiloStore extends ChangeNotifier {
  StabiloStore._(this._db);

  final Database _db;
  final Map<int, StabiloMark> _items = {};
  final Map<StabiloColor, String> _names = {};

  static const maxNameLength = 30;

  static Future<StabiloStore> open() async {
    final store = StabiloStore._(await openUserDatabase());
    await store._load();
    return store;
  }

  Future<void> _load() async {
    _items.clear();
    _names.clear();
    for (final r in await _db.query('stabilo')) {
      final color = StabiloColor.fromId(r['warna'] as int);
      if (color == null) continue;
      final m = StabiloMark(
        surah: r['surah'] as int,
        ayah: r['ayah'] as int,
        color: color,
        createdAt: DateTime.fromMillisecondsSinceEpoch(r['dibuat_pada'] as int),
      );
      _items[m.key] = m;
    }
    for (final r in await _db.query('stabilo_label')) {
      final color = StabiloColor.fromId(r['warna'] as int);
      if (color != null) _names[color] = r['nama'] as String;
    }
  }

  int get count => _items.length;

  int countOf(StabiloColor color) => _items.values.where((m) => m.color == color).length;

  StabiloColor? colorOf(int surah, int ayah) => _items[surah * 1000 + ayah]?.color;

  String nameOf(StabiloColor color) => _names[color] ?? color.defaultName;

  List<StabiloMark> sorted(StabiloOrder order, {StabiloColor? only}) {
    final list = [
      for (final m in _items.values)
        if (only == null || m.color == only) m,
    ];
    switch (order) {
      case StabiloOrder.newest:
        list.sort((a, b) {
          final c = b.createdAt.compareTo(a.createdAt);
          return c != 0 ? c : a.key.compareTo(b.key);
        });
      case StabiloOrder.mushaf:
        list.sort((a, b) => a.key.compareTo(b.key));
    }
    return list;
  }

  /// Beri warna (mengganti warna lama kalau ada).
  Future<void> mark(int surah, int ayah, StabiloColor color) => restore(
    StabiloMark(
      surah: surah,
      ayah: ayah,
      color: color,
      // Dibulatkan ke milidetik, sama dengan yang tersimpan di database.
      createdAt: DateTime.fromMillisecondsSinceEpoch(DateTime.now().millisecondsSinceEpoch),
    ),
  );

  /// Simpan apa adanya (juga untuk tombol Batal, dengan waktu aslinya).
  /// Memori diperbarui dulu (UI langsung berubah), baru ditulis ke database.
  Future<void> restore(StabiloMark m) async {
    _items[m.key] = m;
    notifyListeners();
    await _db.insert('stabilo', {
      'surah': m.surah,
      'ayah': m.ayah,
      'warna': m.color.id,
      'dibuat_pada': m.createdAt.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Hapus warna dan kembalikan tanda yang dihapus (untuk tombol Batal).
  Future<StabiloMark?> remove(int surah, int ayah) async {
    final removed = _items.remove(surah * 1000 + ayah);
    if (removed == null) return null;
    notifyListeners();
    await _db.delete('stabilo', where: 'surah = ? AND ayah = ?', whereArgs: [surah, ayah]);
    return removed;
  }

  /// Ganti nama koleksi. Nama kosong mengembalikan nama bawaan.
  Future<void> rename(StabiloColor color, String name) async {
    var n = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (n.length > maxNameLength) n = n.substring(0, maxNameLength).trim();
    if (n.isEmpty || n == color.defaultName) {
      if (_names.remove(color) == null) return;
      notifyListeners();
      await _db.delete('stabilo_label', where: 'warna = ?', whereArgs: [color.id]);
      return;
    }
    if (_names[color] == n) return;
    _names[color] = n;
    notifyListeners();
    await _db.insert('stabilo_label', {'warna': color.id, 'nama': n}, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
