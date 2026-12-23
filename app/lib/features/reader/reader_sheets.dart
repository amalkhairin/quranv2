import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/quran_repository.dart';
import '../settings/settings_store.dart';

/// Tafsir Kemenag per ayat, dengan tab Ringkas dan Lengkap.
Future<void> showTafsir(BuildContext context, Surah surah, int ayah) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, controller) => _TafsirBody(surah: surah, ayah: ayah, controller: controller),
    ),
  );
}

class _TafsirBody extends StatefulWidget {
  const _TafsirBody({required this.surah, required this.ayah, required this.controller});
  final Surah surah;
  final int ayah;
  final ScrollController controller;

  @override
  State<_TafsirBody> createState() => _TafsirBodyState();
}

class _TafsirBodyState extends State<_TafsirBody> {
  late final Future<Tafsir> _future = context.read<QuranRepository>().tafsir(widget.surah.number, widget.ayah);
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final size = context.watch<SettingsStore>().textSize;
    return FutureBuilder<Tafsir>(
      future: _future,
      builder: (context, snap) {
        final t = snap.data;
        return ListView(
          controller: widget.controller,
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
          children: [
            Text('Tafsir · ${widget.surah.latin} : ${widget.ayah}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            SegmentedTabs(labels: const ['Ringkas', 'Lengkap'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
            const SizedBox(height: 14),
            if (t == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: SelectableText(
                  _tab == 0 ? t.short : t.long,
                  key: ValueKey(_tab),
                  style: TextStyle(fontSize: size, height: 1.7, color: c.ink),
                ),
              ),
            const SizedBox(height: 12),
            Text(_tab == 0 ? 'Sumber: Tafsir Ringkas Kemenag RI' : 'Sumber: Tafsir Tahlili Kemenag RI', style: TextStyle(fontSize: 11.5, color: c.muted)),
          ],
        );
      },
    );
  }
}

/// Info surat (deskripsi dari Kemenag).
Future<void> showSurahInfo(BuildContext context, Surah surah) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.95,
      builder: (context, controller) {
        final c = AppColors.of(context);
        return ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
          children: [
            Text('Surat ${surah.latin}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            Text('${surah.meaning} · ${surah.revelation} · ${surah.ayahCount} ayat', style: TextStyle(color: c.muted, fontSize: 12.5)),
            const SizedBox(height: 12),
            Text(surah.description, style: TextStyle(fontSize: context.read<SettingsStore>().textSize, height: 1.7)),
          ],
        );
      },
    ),
  );
}

/// Pengaturan tampilan bacaan: baris yang ditampilkan, ukuran huruf, tema.
Future<void> showDisplaySettings(BuildContext context) {
  return showModalBottomSheet<void>(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => const _DisplaySheet());
}

class _DisplaySheet extends StatelessWidget {
  const _DisplaySheet();

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final s = context.watch<SettingsStore>();
    Widget toggle(String title, bool value, ValueChanged<bool> onChanged) => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      value: value,
      onChanged: onChanged,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Tampilan bacaan', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          toggle('Latin', s.showLatin, s.setShowLatin),
          toggle('Terjemahan Indonesia', s.showIndonesian, s.setShowIndonesian),
          toggle('Terjemahan Inggris', s.showEnglish, s.setShowEnglish),
          toggle('Tajwid berwarna', s.showTajweed, s.setShowTajweed),
          const SizedBox(height: 8),
          Text('Ukuran teks Arab · ${s.arabicSize.round()}', style: const TextStyle(fontWeight: FontWeight.w600)),
          Slider(value: s.arabicSize, min: 20, max: 40, divisions: 20, onChanged: s.setArabicSize),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(14)),
            child: Text(
              'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(fontFamily: 'AmiriQuran', fontSize: s.arabicSize, height: 2.0),
            ),
          ),
          const SizedBox(height: 12),
          Text('Ukuran teks terjemahan · ${s.textSize.round()}', style: const TextStyle(fontWeight: FontWeight.w600)),
          Slider(value: s.textSize, min: 12, max: 20, divisions: 8, onChanged: s.setTextSize),
          const SizedBox(height: 8),
          const Text('Tema', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          SegmentedTabs(
            labels: const ['Ikuti sistem', 'Terang', 'Gelap'],
            index: switch (s.themeMode) {
              ThemeMode.system => 0,
              ThemeMode.light => 1,
              ThemeMode.dark => 2,
            },
            onChanged: (i) => s.setThemeMode([ThemeMode.system, ThemeMode.light, ThemeMode.dark][i]),
          ),
        ],
      ),
    );
  }
}
