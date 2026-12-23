import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/painted_icons.dart';
import '../../data/models.dart';
import '../../data/quran_repository.dart';
import '../audio/audio_controller.dart';
import '../audio/audio_ui.dart';
import '../bookmark/bookmark_store.dart';
import '../bookmark/bookmark_widgets.dart';
import '../settings/settings_store.dart';
import '../share/share_card.dart' show glueWaqfMarks;
import '../share/share_page.dart';
import '../stabilo/stabilo_store.dart';
import '../stabilo/stabilo_widgets.dart';
import '../tajweed/tajweed.dart';
import '../tajweed/tajweed_sheets.dart';
import 'reader_sheets.dart';

/// Isi daftar bacaan: header surat atau satu ayat.
sealed class _Entry {}

class _HeaderEntry extends _Entry {
  _HeaderEntry(this.surah, {required this.continued});
  final Surah surah;

  /// Benar kalau surat ini dimulai di tengah (awal juz), jadi tanpa basmalah.
  final bool continued;
}

class _AyahEntry extends _Entry {
  _AyahEntry(this.ayah);
  final Ayah ayah;
}

/// Penutup daftar: tombol lanjut ke surat/juz berikutnya.
class _FooterEntry extends _Entry {}

/// Halaman baca per surat atau per juz.
class ReaderPage extends StatefulWidget {
  const ReaderPage.surah({super.key, required int surah, this.initialAyah = 1, this.initialAlignment = 0}) : surahNumber = surah, juzNumber = null;

  const ReaderPage.juz({super.key, required int juz, this.initialAyah, this.initialAlignment = 0}) : juzNumber = juz, surahNumber = null;

  final int? surahNumber;
  final int? juzNumber;

  /// Ayat yang dituju saat dibuka (di surat pertama untuk mode juz).
  final int? initialAyah;

  /// Posisi tepi atas [initialAyah] di layar (0 = paling atas).
  final double initialAlignment;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final ItemScrollController _scroll = ItemScrollController();
  final ItemPositionsListener _positions = ItemPositionsListener.create();
  List<_Entry>? _entries;
  Timer? _saveTimer;
  int? _initialIndex;
  double _initialAlignment = 0;
  SettingsStore? _settings;

  /// Posisi yang menunggu disimpan (disimpan juga saat halaman ditutup).
  ({int surah, int ayah, double alignment})? _pending;
  int _lastAutoScrolled = -1;
  AudioController? _audio;

  /// Data tajwid untuk surat-surat di halaman ini: null = belum diminta (atau gagal),
  /// false = sedang dimuat, true = siap.
  bool? _tajweedReady;

  bool get _isJuz => widget.juzNumber != null;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _positions.itemPositions.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _settings = context.read<SettingsStore>();
    final audio = context.read<AudioController>();
    if (_audio != audio) {
      _audio?.removeListener(_followAudio);
      _audio = audio..addListener(_followAudio);
    }
  }

  Future<void> _load() async {
    final repo = context.read<QuranRepository>();
    final ayat = _isJuz ? await repo.ayatOfJuz(widget.juzNumber!) : await repo.ayatOfSurah(widget.surahNumber!);
    final entries = <_Entry>[];
    for (final a in ayat) {
      if (a.number == 1 || entries.isEmpty) entries.add(_HeaderEntry(repo.surah(a.surah), continued: a.number != 1));
      entries.add(_AyahEntry(a));
    }
    entries.add(_FooterEntry());
    var initial = 0;
    var alignment = 0.0;
    final target = widget.initialAyah;
    if (target != null && target > 1) {
      final firstSurah = ayat.isEmpty ? 0 : ayat.first.surah;
      final i = entries.indexWhere((e) => e is _AyahEntry && e.ayah.surah == firstSurah && e.ayah.number == target);
      if (i > 0) {
        initial = i;
        alignment = widget.initialAlignment.clamp(0.0, 0.95);
      }
    }
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _initialIndex = initial;
      _initialAlignment = alignment;
    });
  }

  /// Muat data tajwid semua surat di halaman ini (sekali), lalu gambar ulang.
  Future<void> _loadTajweed(List<_Entry> entries) async {
    _tajweedReady = false;
    final surahs = {
      for (final e in entries)
        if (e is _HeaderEntry) e.surah.number,
    };
    final ok = await context.read<TajweedRepository>().preload(surahs);
    if (!mounted) return;
    if (!ok) {
      showToast(context, 'Data tajwid tidak bisa dimuat. Teks biasa ditampilkan.');
      return;
    }
    setState(() => _tajweedReady = true);
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    // Simpan posisi terakhir walau halaman ditutup sebelum jeda simpan selesai.
    // Ditunda ke microtask karena pohon widget sedang dikunci saat dispose.
    final pending = _pending;
    final settings = _settings;
    if (pending != null && settings != null) {
      scheduleMicrotask(() => settings.setLastRead(pending.surah, pending.ayah, alignment: pending.alignment));
    }
    _positions.itemPositions.removeListener(_onScroll);
    _audio?.removeListener(_followAudio);
    super.dispose();
  }

  /// Tentukan ayat yang sedang dibaca dari posisi gulir layar, lalu simpan
  /// sebagai "terakhir dibaca" beserta posisinya di layar.
  void _onScroll() {
    final entries = _entries;
    if (entries == null || entries.isEmpty) return;
    final picked = pickReadingIndex(
      positions: [
        for (final p in _positions.itemPositions.value)
          if (p.index < entries.length) (index: p.index, leading: p.itemLeadingEdge, trailing: p.itemTrailingEdge),
      ],
      isAyah: (i) => entries[i] is _AyahEntry,
      lastIndex: entries.length - 1,
    );
    if (picked == null) return;
    final ayah = (entries[picked.index] as _AyahEntry).ayah;
    _pending = (surah: ayah.surah, ayah: ayah.number, alignment: picked.alignment);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), () {
      final p = _pending;
      if (p == null || !mounted) return;
      _pending = null;
      _settings?.setLastRead(p.surah, p.ayah, alignment: p.alignment);
    });
  }

  /// Pindah ke surat/juz sebelumnya (-1) atau berikutnya (+1).
  void _goTo(int delta) {
    final Widget page;
    if (_isJuz) {
      final j = widget.juzNumber! + delta;
      if (j < 1 || j > 30) return;
      page = ReaderPage.juz(juz: j);
    } else {
      final n = widget.surahNumber! + delta;
      if (n < 1 || n > 114) return;
      page = ReaderPage.surah(surah: n);
    }
    HapticFeedback.selectionClick();
    final reduce = MediaQuery.of(context).disableAnimations;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 320),
        reverseTransitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (_, anim, _, child) {
          final t = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: t,
            child: SlideTransition(
              position: Tween(begin: Offset(0.08 * delta, 0), end: Offset.zero).animate(t),
              child: child,
            ),
          );
        },
      ),
    );
  }

  String _navLabel(QuranRepository repo, int n) => _isJuz ? 'Juz $n' : repo.surah(n).latin;

  /// Gulir otomatis mengikuti ayat yang sedang diputar.
  void _followAudio() {
    final audio = _audio;
    final entries = _entries;
    if (audio == null || entries == null || !audio.playing || audio.surah == null) return;
    final index = entries.indexWhere((e) => e is _AyahEntry && e.ayah.surah == audio.surah!.number && e.ayah.number == audio.ayah);
    if (index < 0 || index == _lastAutoScrolled || !_scroll.isAttached) return;
    _lastAutoScrolled = index;
    unawaited(
      _scroll.scrollTo(
        index: index,
        alignment: 0.06,
        duration: MediaQuery.of(context).disableAnimations ? const Duration(milliseconds: 1) : const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  Surah? get _firstSurah {
    final e = _entries;
    if (e == null || e.isEmpty) return null;
    return (e.first as _HeaderEntry).surah;
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final repo = context.read<QuranRepository>();
    final settings = context.watch<SettingsStore>();
    final entries = _entries;
    final audio = context.watch<AudioController>();
    if (settings.showTajweed && entries != null && _tajweedReady == null) {
      unawaited(_loadTajweed(entries));
    }

    final String title;
    final String subtitle;
    final int current = _isJuz ? widget.juzNumber! : widget.surahNumber!;
    final int max = _isJuz ? 30 : 114;
    final String unit = _isJuz ? 'Juz' : 'Surat';
    if (_isJuz) {
      final j = repo.juz(widget.juzNumber!);
      title = 'Juz ${j.number}';
      subtitle = '${repo.surah(j.startSurah).latin} ${j.startAyah} – ${repo.surah(j.endSurah).latin} ${j.endAyah}';
    } else {
      final s = repo.surah(widget.surahNumber!);
      title = s.latin;
      subtitle = '${s.meaning} · ${s.revelation} · ${s.ayahCount} ayat';
    }

    // Surat yang dikendalikan pemutar: sesi yang sedang aktif kalau ada di halaman ini, kalau tidak surat pertama.
    Surah? playerSurah = _firstSurah;
    if (audio.hasSession && entries != null && entries.any((e) => e is _HeaderEntry && e.surah.number == audio.surah!.number)) {
      playerSurah = audio.surah;
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(context),
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
                child: Row(
                  children: [
                    IconButton(tooltip: 'Kembali', onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                    _NavPill(
                      previousTooltip: current > 1 ? '$unit sebelumnya: ${_navLabel(repo, current - 1)}' : '$unit sebelumnya',
                      nextTooltip: current < max ? '$unit berikutnya: ${_navLabel(repo, current + 1)}' : '$unit berikutnya',
                      onPrevious: current > 1 ? () => _goTo(-1) : null,
                      onNext: current < max ? () => _goTo(1) : null,
                    ),
                    IconButton(tooltip: 'Tampilan bacaan', onPressed: () => showDisplaySettings(context), icon: const Icon(Icons.text_fields_rounded)),
                  ],
                ),
              ),
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _ToggleChip(label: 'Latin', selected: settings.showLatin, onTap: () => settings.setShowLatin(!settings.showLatin)),
                    _ToggleChip(label: 'Indonesia', selected: settings.showIndonesian, onTap: () => settings.setShowIndonesian(!settings.showIndonesian)),
                    _ToggleChip(label: 'English', selected: settings.showEnglish, onTap: () => settings.setShowEnglish(!settings.showEnglish)),
                    _ToggleChip(label: 'Tajwid', selected: settings.showTajweed, onTap: () => settings.setShowTajweed(!settings.showTajweed)),
                    if (settings.showTajweed)
                      _ToggleChip(label: 'Warna tajwid', icon: Icons.palette_outlined, selected: false, onTap: () => showTajweedLegend(context)),
                  ],
                ),
              ),
              Expanded(
                child: entries == null
                    ? const Center(child: CircularProgressIndicator())
                    : ScrollablePositionedList.builder(
                        itemCount: entries.length,
                        itemScrollController: _scroll,
                        itemPositionsListener: _positions,
                        initialScrollIndex: _initialIndex ?? 0,
                        initialAlignment: _initialAlignment,
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemBuilder: (context, i) {
                          final e = entries[i];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: switch (e) {
                              _HeaderEntry(:final surah, :final continued) => _SurahHeader(surah: surah, continued: continued),
                              _AyahEntry(:final ayah) => AyahCard(ayah: ayah, surah: repo.surah(ayah.surah)),
                              _FooterEntry() => _ReaderFooter(
                                finishedLabel: title,
                                nextLabel: current < max ? _navLabel(repo, current + 1) : null,
                                onNext: current < max ? () => _goTo(1) : null,
                              ),
                            },
                          );
                        },
                      ),
              ),
              if (playerSurah != null)
                Padding(
                  padding: EdgeInsets.fromLTRB(10, 0, 10, 10 + MediaQuery.paddingOf(context).bottom),
                  child: PlayerBar(contextSurah: playerSurah),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pilih entri ayat yang sedang dibaca dari posisi item di layar
/// (tepi atas dan bawah sebagai pecahan tinggi layar, 0 = atas, 1 = bawah).
/// - Sudah mentok di bawah (entri terakhir terlihat penuh): ayat terakhir.
/// - Masih di paling atas (belum digulir): ayat pertama yang terlihat.
/// - Selain itu: ayat yang dilewati garis baca (seperempat layar dari atas).
/// `alignment` adalah tepi atas ayat itu di layar, untuk mengembalikan tampilan yang sama.
@visibleForTesting
({int index, double alignment})? pickReadingIndex({
  required List<({int index, double leading, double trailing})> positions,
  required bool Function(int index) isAyah,
  required int lastIndex,
  double readingLine = 0.25,
}) {
  if (positions.isEmpty) return null;
  final sorted = [...positions]..sort((a, b) => a.index.compareTo(b.index));
  double alignOf(int i) {
    for (final p in sorted) {
      if (p.index == i) return p.leading.clamp(0.0, 1.0);
    }
    return 0;
  }

  final last = sorted.last;
  if (last.index == lastIndex && last.trailing <= 1.0001) {
    for (var i = lastIndex; i >= 0; i--) {
      if (isAyah(i)) return (index: i, alignment: alignOf(i));
    }
    return null;
  }
  final first = sorted.first;
  if (first.index == 0 && first.leading >= -0.0001) {
    for (final p in sorted) {
      if (isAyah(p.index)) return (index: p.index, alignment: alignOf(p.index));
    }
  }
  for (final p in sorted) {
    if (p.trailing > readingLine && isAyah(p.index)) return (index: p.index, alignment: alignOf(p.index));
  }
  for (final p in sorted.reversed) {
    if (isAyah(p.index)) return (index: p.index, alignment: alignOf(p.index));
  }
  return null;
}

/// Tombol pindah ke surat/juz sebelumnya dan berikutnya di bilah atas.
class _NavPill extends StatelessWidget {
  const _NavPill({required this.previousTooltip, required this.nextTooltip, required this.onPrevious, required this.onNext});
  final String previousTooltip;
  final String nextTooltip;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    Widget button(IconData icon, String tooltip, VoidCallback? onTap) => IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      icon: Icon(icon, size: 22),
      color: c.primary,
      disabledColor: c.muted.withValues(alpha: 0.35),
    );
    return DecoratedBox(
      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(Icons.chevron_left_rounded, previousTooltip, onPrevious),
          Container(width: 1, height: 18, color: c.primary.withValues(alpha: 0.18)),
          button(Icons.chevron_right_rounded, nextTooltip, onNext),
        ],
      ),
    );
  }
}

/// Penutup di akhir surat/juz.
class _ReaderFooter extends StatelessWidget {
  const _ReaderFooter({required this.finishedLabel, required this.nextLabel, required this.onNext});
  final String finishedLabel;
  final String? nextLabel;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Column(
        children: [
          Text(
            'صَدَقَ اللّٰهُ الْعَظِيْمُ',
            textDirection: TextDirection.rtl,
            style: TextStyle(fontFamily: kFontArab, fontSize: 20, height: 1.8, color: c.accent),
          ),
          const SizedBox(height: 8),
          Text(
            'Selesai membaca $finishedLabel',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
          if (nextLabel != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onNext,
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: Text('Lanjut ke $nextLabel', maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  const _ToggleChip({required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 6, top: 4, bottom: 4),
      child: Material(
        color: selected ? c.soft : c.surface,
        shape: StadiumBorder(side: BorderSide(color: selected ? Colors.transparent : c.line)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 15, color: c.primary), const SizedBox(width: 5)],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected || icon != null ? c.primary : c.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SurahHeader extends StatelessWidget {
  const _SurahHeader({required this.surah, required this.continued});
  final Surah surah;
  final bool continued;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Material(
      color: c.primary,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showSurahInfo(context, surah),
        child: Stack(
          children: [
            Positioned(
              right: -8,
              bottom: -6,
              child: CustomPaint(size: const Size(150, 84), painter: MosquePainter(c.onPrimary.withValues(alpha: 0.14))),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                children: [
                  Text(
                    'سورة ${surah.arabic}',
                    textDirection: TextDirection.rtl,
                    style: TextStyle(fontFamily: kFontArab, fontSize: 28, height: 1.7, color: c.onPrimary),
                  ),
                  Text(
                    '${surah.number}. ${surah.latin} · ${surah.meaning}',
                    style: TextStyle(color: c.onPrimary, fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  Text(
                    continued ? 'Lanjutan surat · ketuk untuk info surat' : '${surah.revelation} · ${surah.ayahCount} ayat · ketuk untuk info surat',
                    style: TextStyle(color: c.onPrimary.withValues(alpha: 0.8), fontSize: 11.5),
                  ),
                  if (surah.preBismillah && !continued) ...[
                    const SizedBox(height: 10),
                    Text(
                      'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontFamily: kFontArab, fontSize: 22, height: 1.8, color: c.onPrimary),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu satu ayat dengan aksi putar, tafsir, tandai, dan salin.
class AyahCard extends StatelessWidget {
  const AyahCard({super.key, required this.ayah, required this.surah});
  final Ayah ayah;
  final Surah surah;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final s = context.watch<SettingsStore>();
    final playing = context.select<AudioController, bool>((a) => a.isPlayingAyah(ayah.surah, ayah.number));
    final current = context.select<AudioController, bool>((a) => a.isCurrent(ayah.surah, ayah.number) && a.hasSession);
    final last = s.lastRead;
    final isMarked = last != null && last.surah == ayah.surah && last.ayah == ayah.number;
    final bookmarked = context.select<BookmarkStore, bool>((b) => b.contains(ayah.surah, ayah.number));
    final stabilo = context.select<StabiloStore, StabiloColor?>((st) => st.colorOf(ayah.surah, ayah.number));
    final stabiloName = context.select<StabiloStore, String?>((st) => stabilo == null ? null : st.nameOf(stabilo));
    final brightness = Theme.of(context).brightness;
    // Data tajwid dimuat oleh halaman baca; selama belum siap, tampil teks biasa.
    final tajweed = s.showTajweed ? context.read<TajweedRepository>().peek(ayah.surah, ayah.number) : null;

    final Color background;
    final Color border;
    if (playing) {
      background = c.soft;
      border = c.primary;
    } else if (stabilo != null) {
      background = stabilo.fill(brightness, c.surface);
      border = stabilo.strong(brightness).withValues(alpha: 0.4);
    } else {
      background = c.surface;
      border = c.line;
    }

    final arabicStyle = TextStyle(fontFamily: kFontArab, fontSize: s.arabicSize, height: 2.15, color: c.ink);
    final number = WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      // Tanpa `alignment` supaya ukurannya mengikuti isi, tidak melebar satu baris penuh.
      child: Container(
        constraints: BoxConstraints(minWidth: s.arabicSize * 1.05),
        height: s.arabicSize * 1.05,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(s.arabicSize),
          border: Border.all(color: c.accent, width: 1.5),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
            toArabicDigits(ayah.number),
            style: TextStyle(fontFamily: kFontArab, fontSize: s.arabicSize * 0.5, color: c.accent, height: 1.2),
          ),
        ),
      ),
    );

    return GestureDetector(
      // Tekan lama kartu ayat: stabilo.
      onLongPress: () {
        HapticFeedback.mediumImpact();
        showStabiloPicker(context, surah, ayah.number);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: border, width: playing || stabilo != null ? 1.5 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      StarNumber(text: '${ayah.number}', color: c.primary, size: 34),
                      if (ayah.sajda > 0) _CardChip(label: 'Ayat sajdah', color: c.accent, background: c.highlight),
                      if (isMarked) _CardChip(label: 'Terakhir dibaca', icon: Icons.history_rounded, color: c.primary, background: c.soft),
                      if (stabilo != null && stabiloName != null)
                        _CardChip(
                          label: stabiloName,
                          icon: Icons.border_color_rounded,
                          color: stabilo.strong(brightness),
                          background: stabilo.tint(brightness),
                        ),
                    ],
                  ),
                ),
                _ActionIcon(
                  icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  tooltip: playing ? 'Jeda' : 'Putar ayat ${ayah.number}',
                  active: current,
                  onTap: () {
                    final audio = context.read<AudioController>();
                    if (current) {
                      audio.toggle();
                    } else {
                      requestPlay(context, surah, ayah.number);
                    }
                  },
                ),
                _ActionIcon(icon: Icons.menu_book_rounded, tooltip: 'Tafsir', onTap: () => showTafsir(context, surah, ayah.number)),
                _ActionIcon(
                  icon: bookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                  tooltip: bookmarked ? 'Hapus bookmark ayat ${ayah.number}' : 'Bookmark ayat ${ayah.number}',
                  accent: bookmarked,
                  onTap: () => toggleBookmark(context, surah, ayah.number),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Menu ayat ${ayah.number}',
                  icon: Icon(Icons.more_vert_rounded, size: 20, color: c.muted),
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  onSelected: (v) {
                    switch (v) {
                      case 'copy':
                        Clipboard.setData(
                          ClipboardData(text: '${ayah.arabic}\n\n${ayah.latin}\n\n${ayah.translationId}\n\n(QS. ${surah.latin}: ${ayah.number})'),
                        );
                        showToast(context, 'Ayat ${ayah.number} disalin');
                      case 'last':
                        HapticFeedback.lightImpact();
                        s.setLastRead(ayah.surah, ayah.number);
                        showToast(context, 'Terakhir dibaca: ${surah.latin} ayat ${ayah.number}');
                      case 'share':
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ShareAyahPage(surah: surah, ayah: ayah),
                          ),
                        );
                      case 'stabilo':
                        showStabiloPicker(context, surah, ayah.number);
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'share',
                      child: ListTile(leading: Icon(Icons.image_outlined), title: Text('Bagikan sebagai gambar'), contentPadding: EdgeInsets.zero, dense: true),
                    ),
                    PopupMenuItem(
                      value: 'stabilo',
                      child: ListTile(
                        leading: const Icon(Icons.border_color_outlined),
                        title: Text(stabilo == null ? 'Stabilo ayat' : 'Ganti stabilo'),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'copy',
                      child: ListTile(leading: Icon(Icons.copy_rounded), title: Text('Salin ayat'), contentPadding: EdgeInsets.zero, dense: true),
                    ),
                    if (!isMarked)
                      const PopupMenuItem(
                        value: 'last',
                        child: ListTile(
                          leading: Icon(Icons.history_rounded),
                          title: Text('Tandai terakhir dibaca'),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (tajweed != null)
              TajweedText(
                ayah: tajweed,
                // Tanda waqaf tetap menempel pada kata sebelumnya (panjang teks tidak berubah).
                text: glueWaqfMarks(tajweed.text),
                style: arabicStyle,
                trailing: TextSpan(
                  children: [
                    const TextSpan(text: ' '),
                    number,
                  ],
                ),
                onRuleTap: (rule, fragment) => showTajweedRule(context, rule, fragment),
              )
            else
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${glueWaqfMarks(ayah.arabic)} '),
                    number,
                  ],
                ),
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                style: arabicStyle,
              ),
            if (s.showLatin) ...[
              const SizedBox(height: 6),
              Text(
                ayah.latin,
                style: TextStyle(fontSize: s.textSize - 1, fontStyle: FontStyle.italic, color: c.primary, height: 1.5),
              ),
            ],
            if (s.showIndonesian) ...[const SizedBox(height: 6), Text(ayah.translationId, style: TextStyle(fontSize: s.textSize, height: 1.6))],
            if (s.showEnglish) ...[
              const SizedBox(height: 6),
              Text(
                ayah.translationEn,
                style: TextStyle(fontSize: s.textSize - 1, color: c.muted, height: 1.5),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CardChip extends StatelessWidget {
  const _CardChip({required this.label, required this.color, required this.background, this.icon});
  final String label;
  final Color color;
  final Color background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 3)],
          Text(
            label,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({required this.icon, required this.tooltip, required this.onTap, this.active = false, this.accent = false});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      iconSize: 20,
      icon: Icon(icon, color: accent ? c.accent : (active ? c.primary : c.muted)),
    );
  }
}
