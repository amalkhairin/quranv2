import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import 'share_card.dart';

/// Halaman "Bagikan sebagai gambar": pratinjau kartu, pilih format, lalu bagikan.
class ShareAyahPage extends StatefulWidget {
  const ShareAyahPage({super.key, required this.surah, required this.ayah});
  final Surah surah;
  final Ayah ayah;

  @override
  State<ShareAyahPage> createState() => _ShareAyahPageState();
}

class _ShareAyahPageState extends State<ShareAyahPage> {
  // Diingat selama aplikasi terbuka, supaya berbagi beberapa ayat berturut-turut tidak perlu memilih ulang.
  static ShareFormat _lastFormat = ShareFormat.story;
  static bool _lastTranslation = true;

  final _boundary = GlobalKey();
  late ShareFormat _format = _lastFormat;
  late bool _translation = _lastTranslation;
  late final String _arabic = glueWaqfMarks(widget.ayah.arabic);
  ui.Image? _grain;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    createShareGrain().then((img) {
      if (mounted) {
        setState(() => _grain = img);
      } else {
        img.dispose();
      }
    });
  }

  @override
  void dispose() {
    _grain?.dispose();
    super.dispose();
  }

  void _setFormat(ShareFormat f) {
    HapticFeedback.selectionClick();
    setState(() => _format = _lastFormat = f);
  }

  void _setTranslation(bool v) => setState(() => _translation = _lastTranslation = v);

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // Pastikan tekstur sudah terpasang dan frame terakhir sudah digambar.
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _boundary.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('kartu belum siap');
      final image = await boundary.toImage(pixelRatio: kShareImageWidth / boundary.size.width);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('gagal membuat PNG');

      final dir = Directory(p.join((await getTemporaryDirectory()).path, 'kartu_ayat'));
      await dir.create(recursive: true);
      final file = File(p.join(dir.path, 'QS_${widget.surah.number}_${widget.ayah.number}_${_format.name}.png'));
      await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);

      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: 'QS. ${widget.surah.latin} [${widget.surah.number}]: ${widget.ayah.number}',
          sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (e) {
      debugPrint('Bagikan gambar gagal: $e');
      if (mounted) showToast(context, 'Gambar tidak bisa dibuat. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final translation = _translation ? widget.ayah.translationId : null;

    return AnnotatedRegion(
      value: overlayFor(context),
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Bagikan ayat'),
              Text(
                '${widget.surah.latin} · ayat ${widget.ayah.number}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.muted),
              ),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      // Kartu sebesar mungkin di area pratinjau, dengan rasio format terpilih.
                      final width = math.min(box.maxWidth, box.maxHeight * _format.aspect).floorToDouble();
                      final layout = computeShareLayout(width: width, format: _format, arabic: _arabic, translation: translation);
                      return Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: const [BoxShadow(color: Color(0x55021811), blurRadius: 30, offset: Offset(0, 14))],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: RepaintBoundary(
                              key: _boundary,
                              child: AyahShareCard(
                                width: width,
                                format: _format,
                                surahName: widget.surah.latin,
                                surahNumber: widget.surah.number,
                                ayahNumber: widget.ayah.number,
                                arabic: _arabic,
                                translation: translation,
                                layout: layout,
                                grain: _grain,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              _Controls(
                format: _format,
                translation: _translation,
                cramped: computeShareLayout(width: 360, format: _format, arabic: _arabic, translation: translation).cramped,
                busy: _busy,
                onFormat: _setFormat,
                onTranslation: _setTranslation,
                onShare: _share,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.format,
    required this.translation,
    required this.cramped,
    required this.busy,
    required this.onFormat,
    required this.onTranslation,
    required this.onShare,
  });

  final ShareFormat format;
  final bool translation;
  final bool cramped;
  final bool busy;
  final ValueChanged<ShareFormat> onFormat;
  final ValueChanged<bool> onTranslation;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Material(
      color: c.surface,
      shape: Border(top: BorderSide(color: c.line)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                for (final f in ShareFormat.values) ...[
                  Expanded(
                    child: _FormatPill(format: f, selected: f == format, onTap: () => onFormat(f)),
                  ),
                  if (f != ShareFormat.values.last) const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              value: translation,
              onChanged: onTranslation,
              title: const Text('Tampilkan terjemahan', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              dense: true,
            ),
            if (cramped)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                child: Text(
                  format == ShareFormat.story
                      ? (translation
                            ? 'Ayat ini panjang. Sembunyikan terjemahan agar huruf Arab lebih besar.'
                            : 'Ayat ini panjang, jadi hurufnya diperkecil agar muat.')
                      : 'Ayat ini panjang. Format Story memberi ruang paling lega.',
                  style: TextStyle(fontSize: 12, color: c.muted, height: 1.4),
                ),
              ),
            FilledButton.icon(
              onPressed: busy ? null : onShare,
              icon: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.share_rounded, size: 20),
              label: Text(busy ? 'Menyiapkan gambar…' : 'Bagikan gambar'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormatPill extends StatelessWidget {
  const _FormatPill({required this.format, required this.selected, required this.onTap});
  final ShareFormat format;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? c.soft : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? c.primary : c.line, width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              children: [
                // Ikon kecil berbentuk rasio format.
                Container(
                  width: format.aspect < 1 ? 18 * format.aspect : 18,
                  height: format.aspect < 1 ? 18 : 18 / format.aspect,
                  decoration: BoxDecoration(
                    border: Border.all(color: selected ? c.primary : c.muted, width: 1.5),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  format.label,
                  style: TextStyle(fontSize: 12.5, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? c.primary : c.ink),
                ),
                Text(format.ratioLabel, style: TextStyle(fontSize: 11, color: c.muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
