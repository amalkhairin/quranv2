import 'dart:convert';

import 'package:alquran/features/share/share_card.dart';
import 'package:alquran/features/tajweed/tajweed.dart';
import 'package:alquran/features/tajweed/tajweed_sheets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final repo = TajweedRepository();
  final all = <int, List<TajweedAyah>>{};

  setUpAll(() async {
    for (var n = 1; n <= 114; n++) {
      all[n] = await repo.surah(n);
    }
  });

  test('114 surat, jumlah ayat sama dengan data Al-Quran aplikasi (6236)', () async {
    var total = 0;
    for (var n = 1; n <= 114; n++) {
      final surah = jsonDecode(await rootBundle.loadString('assets/data/surah/${n.toString().padLeft(3, '0')}.json')) as Map<String, dynamic>;
      expect(all[n]!.length, (surah['ayat'] as List).length, reason: 'surat $n');
      total += all[n]!.length;
    }
    expect(total, 6236);
  });

  test('semua bagian valid, setiap hukum dipakai, jumlahnya sesuai data sumber', () {
    final perRule = {for (final r in TajweedRule.values) r: 0};
    for (final list in all.values) {
      for (final a in list) {
        expect(a.text.trim(), a.text);
        var last = 0;
        for (final s in a.spans) {
          expect(s.start, greaterThanOrEqualTo(last));
          expect(s.end, greaterThan(s.start));
          expect(s.end, lessThanOrEqualTo(a.text.length));
          last = s.end;
          perRule[s.rule] = perRule[s.rule]! + 1;
        }
      }
    }
    // Jumlah dari scripts/build_tajweed.py (hasil penjajaran ke teks Utsmani).
    expect(perRule[TajweedRule.hamWasl], 13252);
    expect(perRule[TajweedRule.qalqalah], 3834);
    expect(perRule[TajweedRule.maddaNecessary], 129);
    expect(perRule[TajweedRule.idghamMutaqaribayn], 13);
    expect(perRule.values.every((v) => v > 0), isTrue);
  });

  // Teks ditulis dengan kode Unicode supaya urutan harakat (tasydid lalu fathah) sama persis dengan data.
  test('teks ayat yang dikenal benar', () {
    // بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ
    expect(
      all[1]![0].text,
      '\u0628\u0650\u0633\u0652\u0645\u0650 \u0671\u0644\u0644\u0651\u064E\u0647\u0650 \u0671\u0644\u0631\u0651\u064E\u062D\u0652\u0645\u064E\u0640\u0670\u0646\u0650 \u0671\u0644\u0631\u0651\u064E\u062D\u0650\u064A\u0645\u0650',
    );
    // قُلْ هُوَ ٱللَّهُ أَحَدٌ
    expect(
      all[112]![0].text,
      '\u0642\u064F\u0644\u0652 \u0647\u064F\u0648\u064E \u0671\u0644\u0644\u0651\u064E\u0647\u064F \u0623\u064E\u062D\u064E\u062F\u064C',
    );
    // ٱللَّهُ لَآ إِلَـٰهَ إِلَّا هُوَ ٱلْحَىُّ
    expect(
      all[2]![254].text,
      startsWith(
        '\u0671\u0644\u0644\u0651\u064E\u0647\u064F \u0644\u064E\u0627\u0653 \u0625\u0650\u0644\u064E\u0640\u0670\u0647\u064E \u0625\u0650\u0644\u0651\u064E\u0627 \u0647\u064F\u0648\u064E \u0671\u0644\u0652\u062D\u064E\u0649\u0651\u064F',
      ),
    );
    // مِنَ ٱلْجِنَّةِ وَٱلنَّاسِ
    expect(
      all[114]!.last.text,
      '\u0645\u0650\u0646\u064E \u0671\u0644\u0652\u062C\u0650\u0646\u0651\u064E\u0629\u0650 \u0648\u064E\u0671\u0644\u0646\u0651\u064E\u0627\u0633\u0650',
    );
  });

  test('hukum pada Al-Fatihah ayat 1 tepat di hurufnya', () {
    final a = all[1]![0];
    final got = [for (final s in a.spans) (a.text.substring(s.start, s.end), s.rule)];
    expect(got, [
      ('\u0671', TajweedRule.hamWasl),
      ('\u0671', TajweedRule.hamWasl),
      ('\u0644', TajweedRule.laamShamsiyah),
      ('\u0640\u0670', TajweedRule.maddaNormal),
      ('\u0671', TajweedRule.hamWasl),
      ('\u0644', TajweedRule.laamShamsiyah),
      ('\u0650\u064A', TajweedRule.maddaPermissible),
    ]);
  });

  test('contoh di keterangan warna benar-benar ada di ayatnya dengan hukum yang sama', () {
    expect(kTajweedExamples.keys.toSet(), TajweedRule.values.toSet());
    kTajweedExamples.forEach((rule, ex) {
      final (ref, before, colored, after) = ex;
      final parts = ref.split(':').map(int.parse).toList();
      final a = all[parts[0]]![parts[1] - 1];
      final whole = '$before$colored$after';
      final at = a.text.indexOf(whole);
      expect(at, isNonNegative, reason: '$rule: "$whole" tidak ada di $ref');
      final start = at + before.length;
      expect(
        a.spans.any((s) => s.start == start && s.end == start + colored.length && s.rule == rule),
        isTrue,
        reason: '$rule: bagian berwarna di $ref tidak sama dengan data',
      );
    });
  });

  test('potongan teks kembali utuh; tanda waqaf direkatkan tanpa mengubah panjang', () {
    for (final list in all.values) {
      for (final a in list) {
        final glued = glueWaqfMarks(a.text);
        expect(glued.length, a.text.length);
        final segs = tajweedSegments(a, text: glued);
        expect(segs.map((s) => s.text).join(), glued);
        expect(segs.where((s) => s.rule != null).length, a.spans.length);
      }
    }
  });

  test('huruf Arab di kalimat Latin diisolasi arahnya', () {
    expect(isolateArabic('bertemu «\u0644» atau «\u0631»:'), 'bertemu «\u2068\u0644\u2069» atau «\u2068\u0631\u2069»:');
    expect(isolateArabic('huruf «\u0642 \u0637 \u0628» mati'), 'huruf «\u2068\u0642 \u0637 \u0628\u2069» mati');
    expect(isolateArabic('tanpa huruf Arab'), 'tanpa huruf Arab');
  });

  test('data rusak ditolak', () {
    final codes = [for (final r in TajweedRule.values) r.code];
    String file(List<int> spans, {List<String>? r}) => jsonEncode({
      'n': 1,
      'r': r ?? codes,
      'ayat': [
        {'t': 'abc', 's': spans},
      ],
    });
    expect(parseTajweedSurah(file([0, 2, 0])).single.spans.single.end, 2);
    expect(() => parseTajweedSurah(file([0, 4, 0])), throwsFormatException);
    expect(() => parseTajweedSurah(file([2, 1, 0])), throwsFormatException);
    expect(() => parseTajweedSurah(file([0, 2, 0, 1, 3, 0])), throwsFormatException);
    expect(() => parseTajweedSurah(file([0, 2, 99])), throwsFormatException);
    expect(() => parseTajweedSurah(file([0, 2, 0], r: codes.reversed.toList())), throwsFormatException);
  });

  testWidgets('teks tajwid berwarna sesuai tema dan bagian berwarna bisa diketuk', (tester) async {
    final a = all[112]![0];
    TajweedRule? tapped;
    String? fragment;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Scaffold(
          body: TajweedText(
            ayah: a,
            text: a.text,
            style: const TextStyle(fontSize: 24),
            onRuleTap: (r, f) {
              tapped = r;
              fragment = f;
            },
          ),
        ),
      ),
    );
    final colored = <TextSpan>[];
    tester.widget<RichText>(find.byType(RichText)).text.visitChildren((span) {
      if (span is TextSpan && span.text != null && span.style?.color != null) colored.add(span);
      return true;
    });
    expect(colored.length, a.spans.length);
    final qalqalah = colored.last;
    expect(qalqalah.text, 'د');
    expect(qalqalah.style!.color, TajweedRule.qalqalah.dark);
    (qalqalah.recognizer! as TapGestureRecognizer).onTap!();
    expect(tapped, TajweedRule.qalqalah);
    expect(fragment, 'د');
  });
}
