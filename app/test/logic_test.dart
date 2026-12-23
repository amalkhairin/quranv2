import 'package:alquran/core/text/normalize.dart';
import 'package:alquran/core/utils/dates.dart';
import 'package:alquran/features/reader/reader_page.dart';
import 'package:alquran/features/sedekah/messages.dart';
import 'package:alquran/features/sedekah/streak.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('posisi terakhir dibaca', () {
    // Al-Fatihah: indeks 0 = header, 1..7 = ayat, 8 = penutup.
    bool isAyah(int i) => i >= 1 && i <= 7;

    test('gulir sampai paling bawah: ayat terakhir, bukan ayat yang di atas layar', () {
      final r = pickReadingIndex(
        positions: [(index: 6, leading: 0.05, trailing: 0.5), (index: 7, leading: 0.5, trailing: 0.8), (index: 8, leading: 0.8, trailing: 0.97)],
        isAyah: isAyah,
        lastIndex: 8,
      );
      expect(r?.index, 7);
      expect(r?.alignment, 0.5);
    });

    test('belum digulir: ayat pertama walau pendek', () {
      final r = pickReadingIndex(
        positions: [
          (index: 0, leading: 0, trailing: 0.18),
          (index: 1, leading: 0.18, trailing: 0.24),
          (index: 2, leading: 0.24, trailing: 0.6),
          (index: 3, leading: 0.6, trailing: 1.1),
        ],
        isAyah: isAyah,
        lastIndex: 8,
      );
      expect(r?.index, 1);
    });

    test('di tengah: ayat yang dilewati garis baca, dengan posisinya di layar', () {
      final r = pickReadingIndex(
        positions: [(index: 3, leading: -0.4, trailing: 0.1), (index: 4, leading: 0.1, trailing: 0.5), (index: 5, leading: 0.5, trailing: 1.2)],
        isAyah: isAyah,
        lastIndex: 8,
      );
      expect(r?.index, 4);
      expect(r?.alignment, 0.1);
    });

    test('ayat panjang yang memenuhi layar: ayat itu, posisi dari atas', () {
      final r = pickReadingIndex(positions: [(index: 5, leading: -2.0, trailing: 0.8), (index: 6, leading: 0.8, trailing: 1.5)], isAyah: isAyah, lastIndex: 8);
      expect(r?.index, 5);
      expect(r?.alignment, 0.0);
    });

    test('garis baca jatuh di header surat (mode juz): ayat sesudahnya', () {
      final r = pickReadingIndex(
        positions: [(index: 9, leading: -0.3, trailing: 0.2), (index: 10, leading: 0.2, trailing: 0.45), (index: 11, leading: 0.45, trailing: 1.1)],
        isAyah: (i) => i != 10,
        lastIndex: 40,
      );
      expect(r?.index, 11);
    });
  });

  group('normalisasi', () {
    test('latin bacaan: diakritik dan tanda baca hilang, spasi dibuang', () {
      expect(normLoose('Al-ḥamdu lillāhi rabbil-‘ālamīn(a).'), 'alhamdulillahirabbilalamina');
      expect(normLoose('Al-Baqarah'), normLoose('al baqarah'));
      expect(normLoose("Ali 'Imran"), 'aliimran');
    });

    test('terjemahan: kata dipertahankan', () {
      expect(normWords('Tunjukilah kami jalan yang lurus,'), 'tunjukilah kami jalan yang lurus');
      expect(normWords('(yaitu) jalan—orang'), 'yaitu jalan orang');
    });

    test('arab: harakat dibuang, alif disamakan', () {
      expect(normArabic('الرَّحْمَٰنِ الرَّحِيمِ'), 'الرحمن الرحيم');
      expect(normArabic('أَنْعَمْتَ'), 'انعمت');
      expect(normArabic('﻿بِسْمِ اللَّهِ'), 'بسم الله');
      expect(hasArabic('الحمد'), isTrue);
      expect(hasArabic('alhamdu'), isFalse);
    });
  });

  group('hijriah', () {
    test('cocok dengan kalender acuan', () {
      expect(toHijri(DateTime(2026, 11, 10)).label, '29 Jumadil Awal 1448 H');
      expect(toHijri(DateTime(2026, 3, 20)).label, '1 Syawal 1447 H');
      expect(toHijri(DateTime(2026, 2, 18)).label, '1 Ramadhan 1447 H');
    });

    test('koreksi hari', () {
      // Jumadil Awal di kalender tabular berumur 30 hari.
      expect(toHijri(DateTime(2026, 11, 10), adjustDays: 1).label, '30 Jumadil Awal 1448 H');
      expect(toHijri(DateTime(2026, 11, 10), adjustDays: 2).label, '1 Jumadil Akhir 1448 H');
      expect(toHijri(DateTime(2026, 11, 10), adjustDays: -1).label, '28 Jumadil Awal 1448 H');
    });
  });

  group('streak sedekah', () {
    final today = DateTime(2026, 11, 10);
    List<DateTime> days(List<int> offsets) => offsets.map((o) => DateTime(2026, 11, 10 + o)).toList();

    test('kosong', () {
      final s = computeStreak(const [], today);
      expect(s.current, 0);
      expect(s.total, 0);
      expect(s.doneToday, isFalse);
    });

    test('hari ini belum check-in: streak dihitung sampai kemarin', () {
      final s = computeStreak(days([-3, -2, -1]), today);
      expect(s.current, 3);
      expect(s.doneToday, isFalse);
      expect(s.brokenYesterday, isFalse);
    });

    test('hari ini sudah check-in', () {
      final s = computeStreak(days([-2, -1, 0]), today);
      expect(s.current, 3);
      expect(s.doneToday, isTrue);
    });

    test('ada hari bolong: streak kembali ke 0, rekor dan total tetap', () {
      final s = computeStreak(days([-10, -9, -8, -7, -2]), today);
      expect(s.current, 0);
      expect(s.best, 4);
      expect(s.total, 5);
      expect(s.brokenYesterday, isTrue);
    });

    test('melewati pergantian bulan dan tahun', () {
      final s = computeStreak([DateTime(2026, 12, 30), DateTime(2026, 12, 31), DateTime(2027, 1, 1)], DateTime(2027, 1, 1));
      expect(s.current, 3);
      expect(s.best, 3);
    });

    test('tanggal ganda dihitung sekali', () {
      final s = computeStreak([DateTime(2026, 11, 10, 8), DateTime(2026, 11, 10, 20)], today);
      expect(s.total, 1);
      expect(s.current, 1);
    });
  });

  group('milestone', () {
    test('milestone tersedia dan berurutan', () {
      expect(kMilestones.map((m) => m.days), [1, 3, 7, 10, 30, 50, 100, 365]);
      expect(milestoneFor(10)!.eyebrow, 'Milestone pertama');
      expect(milestoneFor(11), isNull);
      expect(nextMilestone(9)!.days, 10);
      expect(nextMilestone(365), isNull);
      for (final m in kMilestones) {
        expect(m.titles, isNotEmpty);
        expect(m.messages, isNotEmpty);
      }
    });

    test('isi template', () {
      expect(fill('Streak {n} hari', 12), 'Streak 12 hari');
    });
  });
}
