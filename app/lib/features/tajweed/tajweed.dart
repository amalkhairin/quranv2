import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Kelompok hukum tajwid untuk keterangan warna.
enum TajweedGroup {
  mad('Bacaan panjang (mad)'),
  nasal('Dengung dan samar'),
  idgham('Idgham (melebur)'),
  qalqalah('Memantul'),
  silent('Tidak dibaca');

  const TajweedGroup(this.label);
  final String label;
}

/// Hukum tajwid, dengan kode yang sama dengan data (`scripts/build_tajweed.py`, urutan harus sama).
/// Warna mengikuti skema tajwid berwarna quran.com; versi gelap dicerahkan supaya terbaca.
enum TajweedRule {
  hamWasl(
    'ham_wasl',
    'Hamzah washal',
    'Tidak dibaca bila bacaan disambung dari kata sebelumnya. Dibaca hanya saat memulai bacaan dari kata ini.',
    TajweedGroup.silent,
    Color(0xFF9A9FA0),
    Color(0xFF7D8783),
  ),
  laamShamsiyah(
    'laam_shamsiyah',
    'Lam syamsiyah',
    'Lam pada «ال» tidak dibaca; bacaan langsung masuk ke huruf sesudahnya yang bertasydid.',
    TajweedGroup.silent,
    Color(0xFF9A9FA0),
    Color(0xFF7D8783),
  ),
  silent(
    'slnt',
    'Tidak dibaca',
    'Huruf ditulis tetapi tidak dibaca, misalnya alif sesudah wau jamak.',
    TajweedGroup.silent,
    Color(0xFF9A9FA0),
    Color(0xFF7D8783),
  ),
  maddaNormal('madda_normal', "Mad thabi'i", 'Dibaca panjang 2 harakat.', TajweedGroup.mad, Color(0xFF537FFF), Color(0xFF86A5FF)),
  maddaPermissible(
    'madda_permissible',
    "Mad 'aridh lissukun",
    'Mad sebelum huruf terakhir ayat yang dibaca berhenti (waqaf): boleh 2, 4, atau 6 harakat.',
    TajweedGroup.mad,
    Color(0xFF4050FF),
    Color(0xFF9DA6FF),
  ),
  maddaObligatory(
    'madda_obligatory',
    'Mad wajib / mad jaiz',
    'Huruf mad bertemu hamzah, dalam satu kata (wajib muttashil) atau di kata berikutnya (jaiz munfashil): dibaca panjang 4–5 harakat.',
    TajweedGroup.mad,
    Color(0xFF2144C1),
    Color(0xFF6F8FF2),
  ),
  maddaNecessary(
    'madda_necessary',
    'Mad lazim',
    'Huruf mad bertemu huruf bertasydid atau sukun asli, termasuk huruf pembuka surat seperti «الٓمٓ»: dibaca panjang 6 harakat.',
    TajweedGroup.mad,
    Color(0xFF000EBC),
    Color(0xFF5E6BFF),
  ),
  ghunnah('ghunnah', 'Ghunnah', 'Nun atau mim bertasydid: didengungkan sekitar 2 harakat.', TajweedGroup.nasal, Color(0xFFEF7414), Color(0xFFFF9E52)),
  ikhfa(
    'ikhafa',
    'Ikhfa',
    'Nun mati atau tanwin bertemu salah satu dari 15 huruf ikhfa: dibaca samar dengan dengung.',
    TajweedGroup.nasal,
    Color(0xFF9400A8),
    Color(0xFFD27BE8),
  ),
  ikhfaShafawi(
    'ikhafa_shafawi',
    'Ikhfa syafawi',
    'Mim mati bertemu «ب»: dibaca samar dengan dengung di bibir.',
    TajweedGroup.nasal,
    Color(0xFFD500B7),
    Color(0xFFF27ADF),
  ),
  iqlab(
    'iqlab',
    'Iqlab',
    'Nun mati atau tanwin bertemu «ب»: bunyi nun berubah menjadi mim, dengan dengung.',
    TajweedGroup.nasal,
    Color(0xFF0FA3E0),
    Color(0xFF5ED0FF),
  ),
  idghamGhunnah(
    'idgham_ghunnah',
    'Idgham bighunnah',
    'Nun mati atau tanwin bertemu «ي ن م و»: dileburkan ke huruf berikutnya dengan dengung.',
    TajweedGroup.idgham,
    Color(0xFF169777),
    Color(0xFF45C9A2),
  ),
  idghamNoGhunnah(
    'idgham_wo_ghunnah',
    'Idgham bilaghunnah',
    'Nun mati atau tanwin bertemu «ل» atau «ر»: dileburkan tanpa dengung.',
    TajweedGroup.idgham,
    Color(0xFF169200),
    Color(0xFF66CC44),
  ),
  idghamShafawi('idgham_shafawi', 'Idgham mimi', 'Mim mati bertemu «م»: dileburkan dengan dengung.', TajweedGroup.idgham, Color(0xFF58B800), Color(0xFF9BDB4F)),
  idghamMutajanisayn(
    'idgham_mutajanisayn',
    'Idgham mutajanisain',
    'Dua huruf yang makhrajnya sama tetapi sifatnya berbeda, misalnya «د» bertemu «ت»: huruf pertama dileburkan.',
    TajweedGroup.idgham,
    Color(0xFF8E9497),
    Color(0xFF9AA39F),
  ),
  idghamMutaqaribayn(
    'idgham_mutaqaribayn',
    'Idgham mutaqaribain',
    'Dua huruf yang makhraj dan sifatnya berdekatan, misalnya «ل» bertemu «ر»: huruf pertama dileburkan.',
    TajweedGroup.idgham,
    Color(0xFF8E9497),
    Color(0xFF9AA39F),
  ),
  qalqalah('qalaqah', 'Qalqalah', 'Huruf «ق ط ب ج د» yang mati (sukun): dibaca memantul.', TajweedGroup.qalqalah, Color(0xFFDD0008), Color(0xFFFF6B6B));

  const TajweedRule(this.code, this.label, this.description, this.group, this.light, this.dark);
  final String code;
  final String label;
  final String description;
  final TajweedGroup group;
  final Color light;
  final Color dark;

  Color colorFor(Brightness b) => b == Brightness.dark ? dark : light;
}

/// Bungkus potongan huruf Arab di dalam kalimat Latin dengan penanda isolasi arah
/// (U+2068 … U+2069), supaya urutan tanda baca di sekitarnya (mis. «ل» atau «ر») tidak tertukar.
String isolateArabic(String text) =>
    text.replaceAllMapped(RegExp(r'[\u0600-\u06FF]+(?: [\u0600-\u06FF]+)*'), (m) => '\u2068${m[0]}\u2069');

/// Satu bagian berhukum: [start, end) dalam indeks String Dart.
@immutable
class TajweedSpan {
  const TajweedSpan(this.start, this.end, this.rule);
  final int start;
  final int end;
  final TajweedRule rule;
}

/// Teks Utsmani satu ayat beserta bagian-bagian berhukum tajwidnya.
@immutable
class TajweedAyah {
  const TajweedAyah(this.text, this.spans);
  final String text;

  /// Berurutan dan tidak tumpang tindih.
  final List<TajweedSpan> spans;
}

/// Parse satu file `assets/data/tajwid/NNN.json`. Melempar [FormatException]
/// kalau isinya tidak sesuai (urutan hukum beda, bagian di luar teks, dsb.).
List<TajweedAyah> parseTajweedSurah(String raw) {
  final json = jsonDecode(raw) as Map<String, dynamic>;
  final codes = (json['r'] as List).cast<String>();
  if (!listEquals(codes, [for (final r in TajweedRule.values) r.code])) {
    throw const FormatException('Daftar hukum tajwid tidak cocok dengan aplikasi');
  }
  return [
    for (final a in (json['ayat'] as List).cast<Map<String, dynamic>>())
      () {
        final text = a['t'] as String;
        final s = (a['s'] as List).cast<int>();
        if (s.length % 3 != 0) throw const FormatException('Data tajwid rusak');
        final spans = <TajweedSpan>[];
        var last = 0;
        for (var k = 0; k < s.length; k += 3) {
          final start = s[k], end = s[k + 1], rule = s[k + 2];
          if (start < last || end <= start || end > text.length || rule < 0 || rule >= TajweedRule.values.length) {
            throw const FormatException('Bagian tajwid tidak valid');
          }
          spans.add(TajweedSpan(start, end, TajweedRule.values[rule]));
          last = end;
        }
        return TajweedAyah(text, spans);
      }(),
  ];
}

/// Data tajwid per surat, dimuat dari aset saat pertama dibutuhkan lalu disimpan di memori.
class TajweedRepository {
  TajweedRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;
  final AssetBundle _bundle;
  final Map<int, List<TajweedAyah>> _ready = {};
  final Map<int, Future<List<TajweedAyah>>> _loading = {};

  /// Semua ayat satu surat. Kegagalan tidak disimpan, jadi pemanggilan berikutnya mencoba lagi.
  Future<List<TajweedAyah>> surah(int n) async {
    final ready = _ready[n];
    if (ready != null) return ready;
    final future = _loading.putIfAbsent(n, () async {
      final raw = await _bundle.loadString('assets/data/tajwid/${n.toString().padLeft(3, '0')}.json');
      return raw.length > 100000 ? compute(parseTajweedSurah, raw) : parseTajweedSurah(raw);
    });
    try {
      return _ready[n] = await future;
    } finally {
      _loading.remove(n);
    }
  }

  /// Ayat yang sudah dimuat (tanpa menunggu), atau null.
  TajweedAyah? peek(int surah, int number) {
    final list = _ready[surah];
    return list != null && number >= 1 && number <= list.length ? list[number - 1] : null;
  }

  /// Muat beberapa surat (mis. semua surat di satu juz). Mengembalikan false kalau ada yang gagal.
  Future<bool> preload(Iterable<int> surahs) async {
    var ok = true;
    for (final n in surahs.toSet()) {
      try {
        await surah(n);
      } catch (e) {
        debugPrint('Data tajwid surat $n gagal dimuat: $e');
        ok = false;
      }
    }
    return ok;
  }
}

/// Potong teks menjadi bagian biasa dan bagian berhukum (berwarna).
/// Indeks dalam [TajweedAyah.spans] mengacu ke [TajweedAyah.text]; [text] boleh
/// berbeda isi asal panjangnya sama (mis. spasi diganti NBSP).
List<({String text, TajweedRule? rule})> tajweedSegments(TajweedAyah ayah, {String? text}) {
  final t = text ?? ayah.text;
  assert(t.length == ayah.text.length);
  final out = <({String text, TajweedRule? rule})>[];
  var pos = 0;
  for (final s in ayah.spans) {
    if (s.start > pos) out.add((text: t.substring(pos, s.start), rule: null));
    out.add((text: t.substring(s.start, s.end), rule: s.rule));
    pos = s.end;
  }
  if (pos < t.length) out.add((text: t.substring(pos), rule: null));
  return out;
}

/// Teks ayat berwarna tajwid. Bagian berwarna bisa diketuk untuk melihat hukumnya.
/// [trailing] ditempel di akhir (penanda nomor ayat).
class TajweedText extends StatefulWidget {
  const TajweedText({super.key, required this.ayah, required this.text, required this.style, this.trailing, this.onRuleTap});
  final TajweedAyah ayah;

  /// Teks yang ditampilkan (panjang sama dengan [TajweedAyah.text]).
  final String text;
  final TextStyle style;
  final InlineSpan? trailing;
  final void Function(TajweedRule rule, String fragment)? onRuleTap;

  @override
  State<TajweedText> createState() => _TajweedTextState();
}

class _TajweedTextState extends State<TajweedText> {
  final List<TapGestureRecognizer> _recognizers = [];

  void _clear() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final brightness = Theme.of(context).brightness;
    final children = <InlineSpan>[];
    for (final seg in tajweedSegments(widget.ayah, text: widget.text)) {
      final rule = seg.rule;
      if (rule == null) {
        children.add(TextSpan(text: seg.text));
        continue;
      }
      TapGestureRecognizer? tap;
      final onTap = widget.onRuleTap;
      if (onTap != null) {
        tap = TapGestureRecognizer()..onTap = () => onTap(rule, seg.text);
        _recognizers.add(tap);
      }
      // Hanya warna yang berbeda: huruf tetap tersambung karena bentuk huruf
      // dihitung per font, bukan per warna.
      children.add(
        TextSpan(
          text: seg.text,
          style: TextStyle(color: rule.colorFor(brightness)),
          recognizer: tap,
        ),
      );
    }
    final trailing = widget.trailing;
    if (trailing != null) children.add(trailing);
    return Text.rich(
      TextSpan(children: children),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
      style: widget.style,
    );
  }
}
