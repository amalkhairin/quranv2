class Surah {
  const Surah({
    required this.number,
    required this.arabic,
    required this.latin,
    required this.meaning,
    required this.meaningEn,
    required this.revelation,
    required this.ayahCount,
    required this.description,
    required this.preBismillah,
  });

  final int number;
  final String arabic;
  final String latin;
  final String meaning;
  final String meaningEn;
  final String revelation;
  final int ayahCount;
  final String description;
  final bool preBismillah;

  factory Surah.fromRow(Map<String, Object?> r) => Surah(
        number: r['n'] as int,
        arabic: r['ar'] as String,
        latin: r['lt'] as String,
        meaning: r['arti'] as String,
        meaningEn: r['arti_en'] as String,
        revelation: r['rev'] as String,
        ayahCount: r['ayat'] as int,
        description: r['deskripsi'] as String,
        preBismillah: (r['pre_bismillah'] as int) == 1,
      );
}

class Ayah {
  const Ayah({
    required this.id,
    required this.surah,
    required this.number,
    required this.juz,
    required this.page,
    required this.sajda,
    required this.arabic,
    required this.latin,
    required this.translationId,
    required this.translationEn,
  });

  /// Nomor ayat di seluruh Al-Quran (1..6236).
  final int id;
  final int surah;
  final int number;
  final int juz;
  final int page;

  /// 0 = bukan ayat sajdah, 1 = sajdah dianjurkan, 2 = sajdah wajib (menurut data).
  final int sajda;
  final String arabic;
  final String latin;
  final String translationId;
  final String translationEn;

  factory Ayah.fromRow(Map<String, Object?> r) => Ayah(
        id: r['id'] as int,
        surah: r['surah'] as int,
        number: r['ayah'] as int,
        juz: r['juz'] as int,
        page: r['page'] as int,
        sajda: r['sajda'] as int,
        arabic: r['ar'] as String,
        latin: r['lt'] as String,
        translationId: r['tr_id'] as String,
        translationEn: r['tr_en'] as String,
      );
}

class Juz {
  const Juz({
    required this.number,
    required this.startSurah,
    required this.startAyah,
    required this.endSurah,
    required this.endAyah,
    required this.total,
  });

  final int number;
  final int startSurah;
  final int startAyah;
  final int endSurah;
  final int endAyah;
  final int total;

  factory Juz.fromRow(Map<String, Object?> r) => Juz(
        number: r['j'] as int,
        startSurah: r['start_surah'] as int,
        startAyah: r['start_ayah'] as int,
        endSurah: r['end_surah'] as int,
        endAyah: r['end_ayah'] as int,
        total: r['total'] as int,
      );
}

class Qari {
  const Qari({required this.id, required this.name, required this.folder});

  final String id;
  final String name;
  final String folder;

  static String _pad3(int n) => n.toString().padLeft(3, '0');

  String ayahUrl(int surah, int ayah) =>
      'https://cdn.equran.id/audio-partial/$folder/${_pad3(surah)}${_pad3(ayah)}.mp3';

  factory Qari.fromRow(Map<String, Object?> r) =>
      Qari(id: r['id'] as String, name: r['name'] as String, folder: r['folder'] as String);
}

class Doa {
  const Doa({
    required this.id,
    required this.group,
    required this.title,
    required this.arabic,
    required this.latin,
    required this.meaning,
    required this.about,
  });

  final int id;
  final String group;
  final String title;
  final String arabic;
  final String latin;
  final String meaning;
  final String about;

  factory Doa.fromRow(Map<String, Object?> r) => Doa(
        id: r['id'] as int,
        group: r['grup'] as String,
        title: r['nama'] as String,
        arabic: r['ar'] as String,
        latin: r['tr'] as String,
        meaning: r['idn'] as String,
        about: r['tentang'] as String,
      );
}

class Tafsir {
  const Tafsir({required this.short, required this.long});
  final String short;
  final String long;
}

class LastRead {
  const LastRead({required this.surah, required this.ayah, this.alignment = 0});
  final int surah;
  final int ayah;

  /// Posisi tepi atas ayat di layar saat disimpan (0 = paling atas, 1 = paling bawah),
  /// supaya saat dibuka lagi tampilannya sama seperti terakhir kali.
  final double alignment;
}

/// Ayat hasil pencarian, cukup untuk ditampilkan di daftar hasil.
class AyahHit {
  const AyahHit({required this.surah, required this.ayah, required this.text});
  final int surah;
  final int ayah;
  final String text;
}
