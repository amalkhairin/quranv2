import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/quran_repository.dart';
import '../reader/reader_page.dart';
import 'stabilo_store.dart';

/// Pilih warna stabilo untuk satu ayat (dari menu ayat atau tekan lama kartu ayat).
Future<void> showStabiloPicker(BuildContext context, Surah surah, int ayah) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (_) => _StabiloPicker(surah: surah, ayah: ayah),
  );
}

class _StabiloPicker extends StatelessWidget {
  const _StabiloPicker({required this.surah, required this.ayah});
  final Surah surah;
  final int ayah;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final store = context.watch<StabiloStore>();
    final current = store.colorOf(surah.number, ayah);
    final brightness = Theme.of(context).brightness;
    final messenger = ScaffoldMessenger.maybeOf(context);

    void choose(StabiloColor color) {
      HapticFeedback.selectionClick();
      Navigator.of(context).pop();
      unawaited(store.mark(surah.number, ayah, color));
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('${surah.latin} ayat $ayah ditandai: ${store.nameOf(color)}'), duration: const Duration(seconds: 2)));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Stabilo ayat', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          Text('${surah.latin} · Ayat $ayah', style: TextStyle(fontSize: 12.5, color: c.muted)),
          const SizedBox(height: 12),
          for (final color in StabiloColor.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: color == current ? color.fill(brightness, c.surface) : c.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: color == current ? color.strong(brightness) : c.line, width: color == current ? 1.5 : 1),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => choose(color),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    child: Row(
                      children: [
                        StabiloDot(color: color, size: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                store.nameOf(color),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                              ),
                              Text(_countLabel(store.countOf(color), color), style: TextStyle(fontSize: 11.5, color: c.muted)),
                            ],
                          ),
                        ),
                        if (color == current) Icon(Icons.check_circle_rounded, color: color.strong(brightness), size: 22),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    unawaited(showStabiloRename(context));
                  },
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Ubah nama'),
                ),
              ),
              if (current != null)
                Expanded(
                  child: TextButton.icon(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(context).pop();
                      unawaited(store.remove(surah.number, ayah));
                      messenger
                        ?..hideCurrentSnackBar()
                        ..showSnackBar(SnackBar(content: Text('Stabilo dihapus: ${surah.latin} ayat $ayah'), duration: const Duration(seconds: 2)));
                    },
                    style: TextButton.styleFrom(foregroundColor: c.warn),
                    icon: const Icon(Icons.format_color_reset_outlined, size: 18),
                    label: const Text('Hapus stabilo'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

String _countLabel(int n, StabiloColor color) =>
    n == 0 ? 'Stabilo ${color.colorName.toLowerCase()} · belum ada ayat' : 'Stabilo ${color.colorName.toLowerCase()} · $n ayat';

/// Ganti nama kelima koleksi warna.
Future<void> showStabiloRename(BuildContext context) {
  return showModalBottomSheet<void>(context: context, useSafeArea: true, isScrollControlled: true, builder: (_) => const _RenameSheet());
}

class _RenameSheet extends StatefulWidget {
  const _RenameSheet();

  @override
  State<_RenameSheet> createState() => _RenameSheetState();
}

class _RenameSheetState extends State<_RenameSheet> {
  late final Map<StabiloColor, TextEditingController> _controllers = {
    for (final color in StabiloColor.values) color: TextEditingController(text: context.read<StabiloStore>().nameOf(color)),
  };

  @override
  void dispose() {
    for (final t in _controllers.values) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final store = context.read<StabiloStore>();
    Navigator.of(context).pop();
    for (final e in _controllers.entries) {
      await store.rename(e.key, e.value.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Nama koleksi stabilo', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Setiap warna adalah satu koleksi. Kosongkan untuk kembali ke nama bawaan.', style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.5)),
            const SizedBox(height: 12),
            for (final color in StabiloColor.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: _controllers[color],
                  maxLength: StabiloStore.maxNameLength,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: color == StabiloColor.values.last ? TextInputAction.done : TextInputAction.next,
                  onSubmitted: color == StabiloColor.values.last ? (_) => _save() : null,
                  decoration: InputDecoration(
                    labelText: color.colorName,
                    hintText: color.defaultName,
                    counterText: '',
                    prefixIcon: Padding(
                      padding: const EdgeInsets.all(14),
                      child: StabiloDot(color: color, size: 18),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    isDense: true,
                  ),
                ),
              ),
            FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bulatan warna stabilo.
class StabiloDot extends StatelessWidget {
  const StabiloDot({super.key, required this.color, this.size = 14});
  final StabiloColor color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.base,
        shape: BoxShape.circle,
        border: Border.all(color: color.strong(Theme.of(context).brightness).withValues(alpha: 0.35)),
      ),
    );
  }
}

/// Pintu masuk ke koleksi stabilo (di atas daftar bookmark). Tidak tampil kalau belum ada.
class StabiloEntryCard extends StatelessWidget {
  const StabiloEntryCard({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final store = context.watch<StabiloStore>();
    if (store.count == 0) return const SizedBox.shrink();
    final used = [
      for (final color in StabiloColor.values)
        if (store.countOf(color) > 0) color,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SurfaceCard(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StabiloPage())),
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            Icon(Icons.border_color_rounded, size: 20, color: c.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Stabilo ayat', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  Text('${store.count} ayat di ${used.length} koleksi', style: TextStyle(fontSize: 11.5, color: c.muted)),
                ],
              ),
            ),
            for (final color in used)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: StabiloDot(color: color),
              ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: c.muted),
          ],
        ),
      ),
    );
  }
}

/// Semua ayat yang distabilo, bisa disaring per warna (koleksi).
class StabiloPage extends StatefulWidget {
  const StabiloPage({super.key, this.initialColor});
  final StabiloColor? initialColor;

  @override
  State<StabiloPage> createState() => _StabiloPageState();
}

class _StabiloPageState extends State<StabiloPage> {
  late StabiloColor? _filter = widget.initialColor;
  StabiloOrder _order = StabiloOrder.newest;
  final Map<int, Ayah> _ayat = {};
  bool _loading = false;

  Future<void> _loadMissing(List<StabiloMark> items) async {
    if (_loading) return;
    final missing = [
      for (final m in items)
        if (!_ayat.containsKey(m.key)) (m.surah, m.ayah),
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

  void _remove(StabiloMark m) {
    final store = context.read<StabiloStore>();
    final surah = context.read<QuranRepository>().surah(m.surah);
    unawaited(store.remove(m.surah, m.ayah));
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Stabilo dihapus: ${surah.latin} ayat ${m.ayah}'),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(label: 'Batal', onPressed: () => unawaited(store.restore(m))),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final store = context.watch<StabiloStore>();
    final repo = context.read<QuranRepository>();
    final items = store.sorted(_order, only: _filter);
    if (items.any((m) => !_ayat.containsKey(m.key))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadMissing(items));
      });
    }

    Widget chip(String label, bool selected, VoidCallback onTap, {StabiloColor? color}) => Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: selected ? c.soft : c.surface,
        shape: StadiumBorder(side: BorderSide(color: selected ? Colors.transparent : c.line)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (color != null) ...[StabiloDot(color: color, size: 12), const SizedBox(width: 6)],
                Text(
                  label,
                  style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? c.primary : c.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(context),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Stabilo ayat'),
          actions: [IconButton(tooltip: 'Ubah nama koleksi', onPressed: () => showStabiloRename(context), icon: const Icon(Icons.edit_outlined))],
        ),
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
                height: 46,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                  children: [
                    chip('Semua (${store.count})', _filter == null, () => setState(() => _filter = null)),
                    for (final color in StabiloColor.values)
                      chip('${store.nameOf(color)} (${store.countOf(color)})', _filter == color, () => setState(() => _filter = color), color: color),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(12, 6, 12, 24 + MediaQuery.paddingOf(context).bottom),
              sliver: items.isEmpty
                  ? SliverToBoxAdapter(child: _Empty(filtered: _filter != null))
                  : SliverList.builder(
                      itemCount: items.length + 1,
                      itemBuilder: (context, i) {
                        if (i == 0) {
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text('${items.length} ayat', style: TextStyle(fontSize: 12, color: c.muted)),
                                ),
                                chip('Terbaru', _order == StabiloOrder.newest, () => setState(() => _order = StabiloOrder.newest)),
                                chip('Urutan mushaf', _order == StabiloOrder.mushaf, () => setState(() => _order = StabiloOrder.mushaf)),
                              ],
                            ),
                          );
                        }
                        final m = items[i - 1];
                        final surah = repo.surah(m.surah);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Dismissible(
                            key: ValueKey('stabilo-${m.key}'),
                            direction: DismissDirection.endToStart,
                            onDismissed: (_) => _remove(m),
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 22),
                              decoration: BoxDecoration(color: c.flameSoft, borderRadius: BorderRadius.circular(18)),
                              child: Icon(Icons.delete_outline_rounded, color: c.warn),
                            ),
                            child: _StabiloTile(
                              mark: m,
                              surah: surah,
                              ayah: _ayat[m.key],
                              name: store.nameOf(m.color),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ReaderPage.surah(surah: m.surah, initialAyah: m.ayah),
                                ),
                              ),
                              onChangeColor: () => showStabiloPicker(context, surah, m.ayah),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.filtered});
  final bool filtered;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: c.highlight, shape: BoxShape.circle),
            child: Icon(Icons.border_color_rounded, size: 28, color: c.accent),
          ),
          const SizedBox(height: 14),
          Text(filtered ? 'Belum ada ayat di koleksi ini' : 'Belum ada ayat distabilo', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            'Di halaman baca, tekan lama kartu ayat atau buka menu ⋮ lalu pilih "Stabilo ayat". Setiap warna menjadi satu koleksi.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _StabiloTile extends StatelessWidget {
  const _StabiloTile({required this.mark, required this.surah, required this.ayah, required this.name, required this.onTap, required this.onChangeColor});
  final StabiloMark mark;
  final Surah surah;
  final Ayah? ayah;
  final String name;
  final VoidCallback onTap;
  final VoidCallback onChangeColor;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final brightness = Theme.of(context).brightness;
    final a = ayah;
    return SurfaceCard(
      onTap: onTap,
      color: mark.color.fill(brightness, c.surface),
      borderColor: mark.color.strong(brightness).withValues(alpha: 0.35),
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              StabiloDot(color: mark.color, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${surah.latin} · Ayat ${mark.ayah}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: mark.color.strong(brightness)),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Ganti warna ${surah.latin} ayat ${mark.ayah}',
                onPressed: onChangeColor,
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.border_color_outlined, size: 20, color: c.muted),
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
                style: TextStyle(fontSize: 12.5, color: c.ink.withValues(alpha: 0.75), height: 1.5),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
