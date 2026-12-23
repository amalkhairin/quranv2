import 'dart:convert';
import 'dart:io';

import 'package:alquran/features/share/share_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ambil teks ayat langsung dari data aplikasi.
({String ar, String id}) ayat(int surah, int ayah) {
  final file = File('assets/data/surah/${surah.toString().padLeft(3, '0')}.json');
  final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final a = (data['ayat'] as List).cast<Map<String, dynamic>>().firstWhere((x) => x['a'] == ayah);
  return (ar: a['ar'] as String, id: a['id'] as String);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Font asli, supaya ukuran yang diukur sama dengan di HP.
  setUpAll(() async {
    final jakarta = FontLoader('PlusJakartaSans');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      jakarta.addFont(rootBundle.load('assets/fonts/PlusJakartaSans-$w.ttf'));
    }
    await jakarta.load();
    final amiri = FontLoader('AmiriQuran')..addFont(rootBundle.load('assets/fonts/AmiriQuran-Regular.ttf'));
    await amiri.load();
  });

  group('glueWaqfMarks', () {
    test('tanda waqaf direkatkan ke kata sebelumnya, teks lain tidak berubah', () {
      final kursi = ayat(2, 255).ar;
      final glued = glueWaqfMarks(kursi);
      expect(glued.length, kursi.length);
      expect(RegExp(' [ۖ-ۜ]').hasMatch(glued), isFalse);
      expect(glued.replaceAll(' ', ' '), kursi);
    });

    test('ayat tanpa tanda waqaf tidak berubah', () {
      final a = ayat(94, 5).ar;
      expect(glueWaqfMarks(a), a);
    });
  });

  group('computeShareLayout', () {
    test('ayat pendek tampil dengan ukuran penuh', () {
      final a = ayat(94, 5);
      for (final f in ShareFormat.values) {
        final l = computeShareLayout(width: 360, format: f, arabic: a.ar, translation: a.id);
        expect(l.scale, 1, reason: f.name);
        expect(l.cramped, isFalse);
      }
    });

    test('ayat panjang diperkecil; tanpa terjemahan hurufnya lebih besar; Story paling lega', () {
      final a = ayat(2, 255);
      final ar = glueWaqfMarks(a.ar);
      final story = computeShareLayout(width: 360, format: ShareFormat.story, arabic: ar, translation: a.id);
      final storyNoTr = computeShareLayout(width: 360, format: ShareFormat.story, arabic: ar);
      final square = computeShareLayout(width: 360, format: ShareFormat.square, arabic: ar, translation: a.id);
      expect(story.scale, lessThan(1));
      expect(storyNoTr.scale, greaterThan(story.scale));
      expect(square.scale, lessThan(story.scale));
      expect(square.cramped, isTrue);
    });

    test('skala tidak bergantung pada ukuran layar (pratinjau = gambar 1080 px)', () {
      final a = ayat(13, 28);
      final ar = glueWaqfMarks(a.ar);
      final small = computeShareLayout(width: 300, format: ShareFormat.post, arabic: ar, translation: a.id);
      final big = computeShareLayout(width: 1080, format: ShareFormat.post, arabic: ar, translation: a.id);
      expect((small.scale - big.scale).abs(), lessThan(0.03));
    });
  });

  group('AyahShareCard', () {
    // Ayat terpanjang (2:282), ayat dengan banyak tanda waqaf, dan ayat pendek.
    final samples = [(2, 282), (2, 255), (13, 28), (94, 5), (1, 1)];

    for (final f in ShareFormat.values) {
      for (final (s, n) in samples) {
        for (final withTr in [true, false]) {
          testWidgets('${f.name} QS $s:$n ${withTr ? '+terjemahan' : 'tanpa terjemahan'} muat tanpa dipaksa mengecil', (tester) async {
            tester.view.physicalSize = const Size(800, 1400);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            final a = ayat(s, n);
            const width = 360.0;
            final ar = glueWaqfMarks(a.ar);
            final tr = withTr ? a.id : null;
            final layout = computeShareLayout(width: width, format: f, arabic: ar, translation: tr);
            await tester.pumpWidget(
              Directionality(
                textDirection: TextDirection.ltr,
                child: Center(
                  child: AyahShareCard(
                    width: width,
                    format: f,
                    surahName: 'Al-Baqarah',
                    surahNumber: s,
                    ayahNumber: n,
                    arabic: ar,
                    translation: tr,
                    layout: layout,
                  ),
                ),
              ),
            );
            expect(tester.takeException(), isNull);
            expect(tester.getSize(find.byType(AyahShareCard)), Size(width, width / f.aspect));
            // Hitungan tata letak harus cocok dengan hasil render: isi muat di area
            // teks tanpa pengaman FittedBox perlu memperkecil.
            final box = tester.renderObject<RenderBox>(find.byType(FittedBox));
            final content = tester.renderObject<RenderBox>(find.descendant(of: find.byType(FittedBox), matching: find.byType(Column)).first);
            expect(content.size.height, lessThanOrEqualTo(box.size.height + 0.5), reason: 'isi ${content.size} > area ${box.size}');
            expect(content.size.width, lessThanOrEqualTo(box.size.width + 0.5));
          });
        }
      }
    }
  });
}
