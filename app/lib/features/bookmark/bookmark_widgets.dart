import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/dates.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/quran_repository.dart';
import '../reader/reader_page.dart';
import '../stabilo/stabilo_widgets.dart';
import 'bookmark_store.dart';

/// Tambah/hapus bookmark dari kartu ayat, dengan getar ringan dan pesan singkat.
Future<void> toggleBookmark(BuildContext context, Surah surah, int ayah) async {
  HapticFeedback.lightImpact();
  final added = await context.read<BookmarkStore>().toggle(surah.number, ayah);
  if (!context.mounted) return;
  showToast(context, added ? 'Disimpan ke bookmark: ${surah.latin} ayat $ayah' : 'Dihapus dari bookmark: ${surah.latin} ayat $ayah');
}

String _savedLabel(DateTime t) {
  final days = dayNumber(DateTime.now()) - dayNumber(t);
  if (days <= 0) return 'Disimpan hari ini';
  if (days == 1) return 'Disimpan kemarin';
  if (days < 7) return 'Disimpan $days hari lalu';
  return 'Disimpan ${formatDateShort(t)}';
}

/// Daftar bookmark sebagai sliver: pilihan urutan, lalu kartu tiap ayat.
/// Dipakai di tab Bookmark beranda dan di halaman Bookmark.
class BookmarkSliver extends StatefulWidget {
  const BookmarkSliver({super.key});

  @override
  State<BookmarkSliver> createState() => _BookmarkSliverState();
}

class _BookmarkSliverState extends State<BookmarkSliver> {
  BookmarkOrder _order = BookmarkOrder.newest;
  final Map<int, Ayah> _ayat = {};
  bool _loading = false;

  Future<void> _loadMissing(List<Bookmark> items) async {
    if (_loading) return;
    final missing = [
      for (final b in items)
        if (!_ayat.containsKey(b.key)) (b.surah, b.ayah),
    ];
    if (missing.isEmpty) return;
    _loading = true;
    try {
      final ayat = await context.read<QuranRepository>().ayatByRefs(missing);
      if (!mounted) return;
      setState(() {
        for (final a in ayat) {
          _ayat[a.surah * 1000 + a.number] = a;
        }
      });
    } finally {
      _loading = false;
    }
  }

  void _open(Bookmark b) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderPage.surah(surah: b.surah, initialAyah: b.ayah),
      ),
    );
  }

  /// Hapus dari daftar (langsung terlihat), dengan tombol Batal yang
  /// mengembalikannya beserta waktu simpan aslinya.
  void _remove(Bookmark b) {
    final store = context.read<BookmarkStore>();
    final surah = context.read<QuranRepository>().surah(b.surah);
    unawaited(store.remove(b.surah, b.ayah));
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Dihapus: ${surah.latin} ayat ${b.ayah}'),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(label: 'Batal', onPressed: () => unawaited(store.add(b))),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final store = context.watch<BookmarkStore>();
    final items = store.sorted(_order);
    if (items.any((b) => !_ayat.containsKey(b.key))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadMissing(items));
      });
    }

    if (items.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 6, 0, 24),
          child: Column(
            children: [
              const StabiloEntryCard(),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 30, 24, 0),
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(color: c.highlight, shape: BoxShape.circle),
                      child: Icon(Icons.bookmark_border_rounded, size: 30, color: c.accent),
                    ),
                    const SizedBox(height: 14),
                    const Text('Belum ada bookmark', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(
                      'Ketuk ikon bookmark di kartu ayat untuk menyimpannya di sini. Simpan sebanyak yang Anda mau, terpisah dari "terakhir dibaca".',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final repo = context.read<QuranRepository>();
    return SliverList.builder(
      itemCount: items.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(padding: EdgeInsets.only(top: 6), child: StabiloEntryCard()),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('${items.length} ayat disimpan', style: TextStyle(fontSize: 12, color: c.muted)),
                    ),
                    _OrderChip(label: 'Terbaru', selected: _order == BookmarkOrder.newest, onTap: () => setState(() => _order = BookmarkOrder.newest)),
                    const SizedBox(width: 6),
                    _OrderChip(label: 'Urutan mushaf', selected: _order == BookmarkOrder.mushaf, onTap: () => setState(() => _order = BookmarkOrder.mushaf)),
                  ],
                ),
              ),
            ],
          );
        }
        final b = items[i - 1];
        final surah = repo.surah(b.surah);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Dismissible(
            key: ValueKey('bookmark-${b.key}'),
            direction: DismissDirection.endToStart,
            onDismissed: (_) => _remove(b),
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 22),
              decoration: BoxDecoration(color: c.flameSoft, borderRadius: BorderRadius.circular(18)),
              child: Icon(Icons.delete_outline_rounded, color: c.warn),
            ),
            child: _BookmarkTile(bookmark: b, surah: surah, ayah: _ayat[b.key], onTap: () => _open(b), onRemove: () => _remove(b)),
          ),
        );
      },
    );
  }
}

class _OrderChip extends StatelessWidget {
  const _OrderChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Material(
      color: selected ? c.soft : c.surface,
      shape: StadiumBorder(side: BorderSide(color: selected ? Colors.transparent : c.line)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? c.primary : c.muted),
          ),
        ),
      ),
    );
  }
}

class _BookmarkTile extends StatelessWidget {
  const _BookmarkTile({required this.bookmark, required this.surah, required this.ayah, required this.onTap, required this.onRemove});
  final Bookmark bookmark;
  final Surah surah;
  final Ayah? ayah;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final a = ayah;
    return SurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.bookmark_rounded, size: 18, color: c.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${surah.latin} · Ayat ${bookmark.ayah}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${a != null ? 'Juz ${a.juz} · ' : ''}${_savedLabel(bookmark.createdAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Hapus bookmark ${surah.latin} ayat ${bookmark.ayah}',
                onPressed: onRemove,
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.bookmark_remove_outlined, size: 20, color: c.muted),
              ),
            ],
          ),
          if (a != null) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                a.arabic,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: kFontArab, fontSize: 21, height: 1.9, color: c.ink),
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(
                a.translationId,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.5),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Halaman Bookmark (dari menu Lainnya).
class BookmarksPage extends StatelessWidget {
  const BookmarksPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('Bookmark')),
        body: CustomScrollView(
          slivers: [SliverPadding(padding: EdgeInsets.fromLTRB(12, 4, 12, 24 + MediaQuery.paddingOf(context).bottom), sliver: const BookmarkSliver())],
        ),
      ),
    );
  }
}
