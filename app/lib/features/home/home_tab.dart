import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/painted_icons.dart';
import '../../data/models.dart';
import '../../data/quran_repository.dart';
import '../bookmark/bookmark_store.dart';
import '../bookmark/bookmark_widgets.dart';
import '../prayer/prayer_calc.dart';
import '../reader/reader_page.dart';
import '../reader/reader_sheets.dart';
import '../search/search_page.dart';
import '../sedekah/sedekah_widgets.dart';
import '../settings/settings_store.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.onOpenPrayer, required this.bottomSpace});
  final VoidCallback onOpenPrayer;
  final double bottomSpace;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  int _tab = 0;

  void _openReader(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final repo = context.read<QuranRepository>();
    final last = context.select<SettingsStore, LastRead?>((s) => s.lastRead);
    final bookmarkCount = context.select<BookmarkStore, int>((b) => b.count);

    return CustomScrollView(
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
            sliver: SliverList.list(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("Assalamu'alaikum", style: TextStyle(fontSize: 12, color: c.muted)),
                          const Text('Al-Quran', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
                        ],
                      ),
                    ),
                    _SquareButton(icon: Icons.tune_rounded, tooltip: 'Tampilan bacaan', onTap: () => showDisplaySettings(context)),
                  ],
                ),
                const SizedBox(height: 14),
                Material(
                  color: c.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: c.line),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _openReader(const SearchPage()),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      child: Row(
                        children: [
                          Icon(Icons.search_rounded, size: 20, color: c.muted),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Cari surat, terjemahan, atau 2:255',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: c.muted, fontSize: 13.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _NextPrayerCard(onTap: widget.onOpenPrayer),
                const SizedBox(height: 14),
                const SedekahCard(),
                if (last != null) ...[
                  const SizedBox(height: 14),
                  _LastReadCard(
                    last: last,
                    onTap: () => _openReader(ReaderPage.surah(surah: last.surah, initialAyah: last.ayah, initialAlignment: last.alignment)),
                  ),
                ],
                const SizedBox(height: 14),
                SegmentedTabs(
                  labels: ['Surat', 'Juz', if (bookmarkCount > 0) 'Bookmark ($bookmarkCount)' else 'Bookmark'],
                  index: _tab,
                  onChanged: (i) => setState(() => _tab = i),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, widget.bottomSpace),
          sliver: _tab == 2
              ? const BookmarkSliver()
              : _tab == 0
              ? SliverList.builder(
                  itemCount: repo.surahs.length,
                  itemBuilder: (context, i) {
                    final s = repo.surahs[i];
                    return _ListRow(
                      number: '${s.number}',
                      title: s.latin,
                      subtitle: '${s.revelation} · ${s.ayahCount} ayat · ${s.meaning}',
                      arabic: s.arabic,
                      onTap: () => _openReader(ReaderPage.surah(surah: s.number)),
                    );
                  },
                )
              : SliverList.builder(
                  itemCount: repo.juzList.length,
                  itemBuilder: (context, i) {
                    final j = repo.juzList[i];
                    return _ListRow(
                      number: '${j.number}',
                      title: 'Juz ${j.number}',
                      subtitle: '${repo.surah(j.startSurah).latin} ${j.startAyah} – ${repo.surah(j.endSurah).latin} ${j.endAyah} · ${j.total} ayat',
                      onTap: () => _openReader(ReaderPage.juz(juz: j.number)),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: c.line),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(width: 40, height: 40, child: Icon(icon, size: 19, color: c.ink)),
        ),
      ),
    );
  }
}

class _ListRow extends StatelessWidget {
  const _ListRow({required this.number, required this.title, required this.subtitle, this.arabic, required this.onTap});
  final String number;
  final String title;
  final String subtitle;
  final String? arabic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.line)),
        ),
        child: Row(
          children: [
            StarNumber(text: number, color: c.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  Text(subtitle, style: TextStyle(fontSize: 11.5, color: c.muted)),
                ],
              ),
            ),
            if (arabic != null)
              Text(
                arabic!,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: kFontArab, fontSize: 20, color: c.ink),
              ),
          ],
        ),
      ),
    );
  }
}

class _LastReadCard extends StatelessWidget {
  const _LastReadCard({required this.last, required this.onTap});
  final LastRead last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final surah = context.read<QuranRepository>().surah(last.surah);
    return SurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.auto_stories_rounded, size: 19, color: c.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Terakhir dibaca', style: TextStyle(fontSize: 11, color: c.muted)),
                Text('${surah.latin} · Ayat ${last.ayah}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(value: last.ayah / surah.ayahCount, minHeight: 4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right_rounded, color: c.muted),
        ],
      ),
    );
  }
}

/// Kartu hijau hitung mundur ke sholat berikutnya.
class _NextPrayerCard extends StatefulWidget {
  const _NextPrayerCard({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_NextPrayerCard> createState() => _NextPrayerCardState();
}

class _NextPrayerCardState extends State<_NextPrayerCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final loc = context.select<SettingsStore, String>((s) => '${s.location.lat},${s.location.lng},${s.location.label}');
    final location = context.read<SettingsStore>().location;
    final now = DateTime.now();
    final next = nextPrayer(now, location.lat, location.lng);
    return Material(
      key: ValueKey(loc),
      color: c.primary,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        child: Stack(
          children: [
            Positioned(
              right: -8,
              bottom: -6,
              child: CustomPaint(size: const Size(150, 84), painter: MosquePainter(c.onPrimary.withValues(alpha: 0.16))),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Menuju ${next.prayer.label}', style: TextStyle(color: c.onPrimary.withValues(alpha: 0.85), fontSize: 12)),
                  Text(
                    formatTime(next.time),
                    style: TextStyle(
                      color: c.onPrimary,
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    'dalam ${formatCountdown(next.time.difference(now))}',
                    style: TextStyle(color: c.onPrimary.withValues(alpha: 0.92), fontSize: 12.5, fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.place_outlined, size: 14, color: c.onPrimary.withValues(alpha: 0.85)),
                      const SizedBox(width: 4),
                      Text(location.label, style: TextStyle(color: c.onPrimary.withValues(alpha: 0.85), fontSize: 11.5)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
