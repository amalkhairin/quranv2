import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../settings/settings_store.dart';
import 'tajweed.dart';

/// Contoh tiap hukum, diambil persis dari data (diuji di test/tajweed_test.dart).
/// Ditulis dengan kode Unicode supaya urutan harakat sama persis dengan data
/// (editor bisa menormalkan urutan tasydid dan fathah):
/// ayat, teks sebelum bagian berwarna, bagian berwarna, teks sesudahnya.
const Map<TajweedRule, (String ref, String before, String colored, String after)> kTajweedExamples = {
  TajweedRule.hamWasl: ('1:1', '', '\u0671', '\u0644\u0644\u0651\u064E\u0647\u0650'), // [ٱ]للَّهِ
  TajweedRule.laamShamsiyah: ('1:1', '\u0671', '\u0644', '\u0631\u0651\u064E\u062D\u0652\u0645\u064E\u0640\u0670\u0646\u0650'), // ٱ[ل]رَّحْمَـٰنِ
  TajweedRule.silent: ('103:3', '\u0621\u064E\u0627\u0645\u064E\u0646\u064F\u0648', '\u0627\u06DF', ''), // ءَامَنُو[ا۟]
  TajweedRule.maddaNormal: ('1:1', '\u0671\u0644\u0631\u0651\u064E\u062D\u0652\u0645\u064E', '\u0640\u0670', '\u0646\u0650'), // ٱلرَّحْمَ[ـٰ]نِ
  TajweedRule.maddaPermissible: ('1:1', '\u0671\u0644\u0631\u0651\u064E\u062D', '\u0650\u064A', '\u0645\u0650'), // ٱلرَّح[ِي]مِ
  TajweedRule.maddaObligatory: ('108:1', '\u0625\u0650\u0646\u0651', '\u064E\u0627\u0653', ''), // إِنّ[َآ]
  TajweedRule.maddaNecessary: ('1:7', '\u0671\u0644\u0636\u0651', '\u064E\u0627', '\u0653\u0644\u0651\u0650\u064A\u0646\u064E'), // ٱلضّ[َا]ٓلِّينَ
  TajweedRule.ghunnah: (
    '113:4',
    '\u0671\u0644',
    '\u0646\u0651',
    '\u064E\u0641\u0651\u064E\u0640\u0670\u062B\u064E\u0640\u0670\u062A\u0650',
  ), // ٱل[نّ]َفَّـٰثَـٰتِ
  TajweedRule.ikhfa: ('113:2', '\u0645\u0650', '\u0646 \u0634', '\u064E\u0631\u0651\u0650'), // مِ[ن ش]َرِّ
  TajweedRule.ikhfaShafawi: (
    '2:8',
    '\u0647',
    '\u064F\u0645 \u0628',
    '\u0650\u0645\u064F\u0624\u0652\u0645\u0650\u0646\u0650\u064A\u0646\u064E',
  ), // ه[ُم ب]ِمُؤْمِنِينَ
  TajweedRule.iqlab: ('2:10', '\u0623\u064E\u0644\u0650\u064A', '\u0645\u064C\u06E2 \u0628', '\u0650\u0645\u064E\u0627'), // أَلِي[مٌۢ ب]ِمَا
  TajweedRule.idghamGhunnah: ('2:5', '\u0647\u064F', '\u062F\u064B\u0649 \u0645', '\u0651\u0650\u0646'), // هُ[دًى م]ِّن
  TajweedRule.idghamNoGhunnah: ('112:4', '\u064A\u064E\u0643', '\u064F\u0646 \u0644', '\u0651\u064E\u0647\u064F\u06E5'), // يَك[ُن ل]َّهُۥ
  TajweedRule.idghamShafawi: (
    '2:10',
    '\u0642\u064F\u0644\u064F\u0648\u0628\u0650\u0647',
    '\u0650\u0645 \u0645',
    '\u0651\u064E\u0631\u064E\u0636\u064C',
  ), // قُلُوبِه[ِم م]َّرَضٌ
  TajweedRule.idghamMutajanisayn: ('2:233', '\u0623\u064E\u0631\u064E', '\u062F', '\u062A\u0651\u064F\u0645\u0652'), // أَرَ[د]تُّمْ
  TajweedRule.idghamMutaqaribayn: ('77:20', '\u0646\u064E\u062E\u0652\u0644\u064F', '\u0642', '\u0643\u0651\u064F\u0645'), // نَخْلُ[ق]كُّم
  TajweedRule.qalqalah: ('112:1', '\u0623\u064E\u062D\u064E', '\u062F', '\u064C'), // أَحَ[د]ٌ
};

/// Penjelasan satu hukum (saat bagian berwarna di ayat diketuk).
Future<void> showTajweedRule(BuildContext context, TajweedRule rule, String fragment) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) {
      final c = AppColors.of(context);
      final color = rule.colorFor(Theme.of(context).brightness);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _Swatch(color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(rule.label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      Text(rule.group.label, style: TextStyle(fontSize: 12, color: c.muted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(14)),
              child: Text(
                fragment.trim(),
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: kFontArab, fontSize: 34, height: 2.0, color: color),
              ),
            ),
            const SizedBox(height: 12),
            Text(isolateArabic(rule.description), style: TextStyle(fontSize: 14, height: 1.6, color: c.ink)),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                showTajweedLegend(context);
              },
              icon: const Icon(Icons.palette_outlined, size: 18),
              label: const Text('Lihat semua warna tajwid'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            ),
          ],
        ),
      );
    },
  );
}

/// Keterangan semua warna tajwid, dikelompokkan, dengan contoh dari Al-Quran.
Future<void> showTajweedLegend(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, controller) => _LegendBody(controller: controller),
    ),
  );
}

class _LegendBody extends StatelessWidget {
  const _LegendBody({required this.controller});
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final s = context.watch<SettingsStore>();
    final brightness = Theme.of(context).brightness;
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
      children: [
        const Text('Warna tajwid', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          'Warna menandai hukum bacaan. Ketuk bagian berwarna di ayat untuk melihat penjelasannya. '
          'Bagian tanpa warna dibaca seperti biasa.',
          style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.5),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Tajwid berwarna', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          subtitle: Text('Teks memakai rasm Utsmani seperti mushaf', style: TextStyle(fontSize: 12, color: c.muted)),
          value: s.showTajweed,
          onChanged: s.setShowTajweed,
        ),
        for (final group in TajweedGroup.values) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 6),
            child: Text(
              group.label.toUpperCase(),
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: c.muted),
            ),
          ),
          for (final rule in TajweedRule.values.where((r) => r.group == group)) _LegendRow(rule: rule, brightness: brightness),
        ],
        const SizedBox(height: 16),
        Text('Sumber data tajwid: quran.com. Contoh diambil dari ayat yang disebutkan.', style: TextStyle(fontSize: 11.5, color: c.muted)),
      ],
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.rule, required this.brightness});
  final TajweedRule rule;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final color = rule.colorFor(brightness);
    final ex = kTajweedExamples[rule]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: _Swatch(color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(rule.label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(isolateArabic(rule.description), style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.45)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: ex.$2),
                      TextSpan(
                        text: ex.$3,
                        style: TextStyle(color: color),
                      ),
                      TextSpan(text: ex.$4),
                    ],
                  ),
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontFamily: kFontArab, fontSize: 22, height: 1.9, color: c.ink),
                ),
                const SizedBox(height: 4),
            Text('QS ${ex.$1}', style: TextStyle(fontSize: 10.5, color: c.muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
