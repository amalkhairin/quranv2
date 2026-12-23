/// Normalisasi teks untuk pencarian. Dipakai saat impor data (kolom *_norm)
/// dan saat memproses kata kunci, jadi keduanya selalu cocok.
library;

const Map<String, String> _latinFold = {
  'ā': 'a', 'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a',
  'ē': 'e', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'ī': 'i', 'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ō': 'o', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
  'ū': 'u', 'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ḥ': 'h', 'ẖ': 'h',
  'ṣ': 's', 'ṡ': 's', 'ś': 's', 'š': 's',
  'ḍ': 'd', 'ḏ': 'd',
  'ṭ': 't', 'ṯ': 't',
  'ẓ': 'z', 'ż': 'z', 'ž': 'z',
  'ñ': 'n', 'ṅ': 'n', 'ç': 'c', 'ġ': 'g', 'ṛ': 'r', 'ṃ': 'm', 'ḳ': 'k',
};

final RegExp _notAlnum = RegExp(r'[^a-z0-9]');
final RegExp _notAlnumRun = RegExp(r'[^a-z0-9]+');
final RegExp _arabicMarks = RegExp('[ؐ-ًؚ-ٰٟۖ-ۭـ﻿]');
final RegExp _alifVariants = RegExp('[آأإٱ]');
final RegExp _spaces = RegExp(r'\s+');
final RegExp _arabicChar = RegExp('[؀-ۿ]');

/// Huruf kecil dan tanpa diakritik latin (ā -> a, ḥ -> h).
String foldLatin(String input) {
  final lower = input.toLowerCase();
  final buf = StringBuffer();
  for (final rune in lower.runes) {
    final ch = String.fromCharCode(rune);
    buf.write(_latinFold[ch] ?? ch);
  }
  return buf.toString();
}

/// Untuk teks latin bacaan dan nama surat: semua selain huruf/angka dibuang,
/// termasuk spasi, supaya "al baqarah", "al-baqarah", dan "albaqarah" sama.
String normLoose(String input) => foldLatin(input).replaceAll(_notAlnum, '');

/// Untuk terjemahan: kata dipertahankan, tanda baca menjadi spasi.
String normWords(String input) => foldLatin(input).replaceAll(_notAlnumRun, ' ').trim();

/// Untuk teks Arab: harakat dibuang dan variasi huruf disamakan.
String normArabic(String input) => input
    .replaceAll(_arabicMarks, '')
    .replaceAll(_alifVariants, 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(_spaces, ' ')
    .trim();

bool hasArabic(String input) => _arabicChar.hasMatch(input);
