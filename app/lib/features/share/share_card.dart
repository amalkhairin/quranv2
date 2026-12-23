import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Ukuran gambar yang dibagikan. Semua ukuran di kartu dihitung sebagai
/// pecahan dari lebar kartu, jadi pratinjau di layar dan PNG 1080 px identik.
enum ShareFormat {
  story('Story', '9:16', 9 / 16, 0.14, 0.035),
  post('Post', '4:5', 4 / 5, 0.12, 0.032),
  square('Persegi', '1:1', 1, 0.105, 0.030);

  const ShareFormat(this.label, this.ratioLabel, this.aspect, this.arabicBase, this.translationBase);
  final String label;
  final String ratioLabel;

  /// Lebar dibagi tinggi.
  final double aspect;

  /// Ukuran huruf Arab dan terjemahan pada skala penuh, sebagai pecahan lebar.
  final double arabicBase;
  final double translationBase;
}

/// Lebar gambar hasil ekspor (piksel).
const double kShareImageWidth = 1080;

// Tata letak "Bingkai" (pecahan dari lebar kartu).
const double _padX = 0.13;
const double _padTop = 0.13;
const double _padBottom = 0.12;
const double _metaGap = 0.04;
const double _frameInset = 0.05;
const double _gapBase = 0.06;
const double _translationMax = 0.62;
const double _metaSize = 0.0255;
const double _metaHeight = 1.4;
const double _arabicHeight = 2.05;
const double _translationHeight = 1.62;
const double _minScale = 0.1;

const Color _ink = Color(0xFFECFAF3);

/// Rekatkan tanda waqaf mushaf (ۖ ۗ ۚ ...) ke kata sebelumnya dengan spasi
/// tak-terputus, supaya tidak pernah jatuh sendirian di awal baris.
String glueWaqfMarks(String text) => text.replaceAllMapped(RegExp('[ ]([ۖ-ۜ۟-ۨ])'), (m) => ' ${m[1]}');

TextStyle shareArabicStyle(double width, ShareFormat format, double scale) =>
    TextStyle(inherit: false, fontFamily: kFontArab, fontSize: width * format.arabicBase * scale, height: _arabicHeight, color: _ink);

/// Terjemahan mengecil lebih pelan dari teks Arab supaya tetap terbaca, tapi
/// untuk ayat sangat panjang ikut mengecil terus agar semuanya muat.
double _translationFactor(double scale) => scale >= 0.4 ? 0.6 + 0.4 * scale : 1.9 * scale;

TextStyle shareTranslationStyle(double width, ShareFormat format, double scale) => TextStyle(
  inherit: false,
  fontFamily: kFontLatin,
  fontSize: width * format.translationBase * _translationFactor(scale),
  height: _translationHeight,
  fontWeight: FontWeight.w400,
  color: _ink.withValues(alpha: 0.78),
);

TextStyle _metaStyle(double width) {
  final size = width * _metaSize;
  return TextStyle(
    inherit: false,
    fontFamily: kFontLatin,
    fontSize: size,
    height: _metaHeight,
    fontWeight: FontWeight.w600,
    letterSpacing: size * 0.2,
    color: _ink.withValues(alpha: 0.46),
    fontFeatures: const [ui.FontFeature.tabularFigures()],
  );
}

/// Hasil hitung tata letak: skala huruf dan lebar kotak teks yang membuat
/// baris-barisnya seimbang (tidak ada satu kata menggantung di baris terakhir).
@immutable
class ShareCardLayout {
  const ShareCardLayout({required this.scale, required this.arabicWidth, required this.translationWidth});
  final double scale;
  final double arabicWidth;
  final double translationWidth;

  /// Ayat terlalu panjang untuk format ini sehingga huruf diperkecil banyak.
  bool get cramped => scale < 0.5;
}

TextPainter _painter(String text, TextStyle style, TextDirection dir, double maxWidth) => TextPainter(
  text: TextSpan(text: text, style: style),
  textDirection: dir,
  textAlign: TextAlign.center,
  textScaler: TextScaler.noScaling,
)..layout(maxWidth: maxWidth);

/// Lebar tersempit yang tetap menghasilkan jumlah baris yang sama.
double _balancedWidth(String text, TextStyle style, TextDirection dir, double maxWidth) {
  final tp = _painter(text, style, dir, maxWidth);
  try {
    final lines = tp.computeLineMetrics();
    if (lines.length <= 1) {
      final widest = lines.fold<double>(0, (w, l) => math.max(w, l.width));
      return math.min(maxWidth, widest.ceilToDouble() + 2);
    }
    var lo = maxWidth * 0.3, hi = maxWidth;
    for (var i = 0; i < 14; i++) {
      final mid = (lo + hi) / 2;
      tp.layout(maxWidth: mid);
      if (tp.computeLineMetrics().length > lines.length) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return math.min(maxWidth, hi.ceilToDouble() + 2);
  } finally {
    tp.dispose();
  }
}

/// Cari skala huruf terbesar (≤ 1) yang membuat ayat dan terjemahan muat di kartu.
ShareCardLayout computeShareLayout({required double width, required ShareFormat format, required String arabic, String? translation}) {
  final height = width / format.aspect;
  final inner = width * (1 - 2 * _padX);
  final trMax = math.min(inner, width * _translationMax);
  final metaLine = width * _metaSize * _metaHeight;
  final available = height - width * (_padTop + _padBottom) - 2 * (metaLine + width * _metaGap);

  double contentHeight(double k) {
    final ar = _painter(arabic, shareArabicStyle(width, format, k), TextDirection.rtl, inner);
    var total = ar.height;
    ar.dispose();
    if (translation != null) {
      final tr = _painter(translation, shareTranslationStyle(width, format, k), TextDirection.ltr, trMax);
      total += 2 * width * _gapBase * k + _hairThickness(width) + tr.height;
      tr.dispose();
    }
    return total;
  }

  var scale = 1.0;
  if (contentHeight(1) > available) {
    var lo = _minScale, hi = 1.0;
    for (var i = 0; i < 16; i++) {
      final mid = (lo + hi) / 2;
      if (contentHeight(mid) > available) {
        hi = mid;
      } else {
        lo = mid;
      }
    }
    scale = lo;
  }

  return ShareCardLayout(
    scale: scale,
    arabicWidth: _balancedWidth(arabic, shareArabicStyle(width, format, scale), TextDirection.rtl, inner),
    translationWidth: translation == null ? trMax : _balancedWidth(translation, shareTranslationStyle(width, format, scale), TextDirection.ltr, trMax),
  );
}

double _hairThickness(double width) => math.max(1, width / 360);

/// Tekstur grain halus (deterministik) supaya gradasi tidak terlihat datar.
Future<ui.Image> createShareGrain({int size = 160, int seed = 7}) {
  final rnd = math.Random(seed);
  final pixels = Uint8List(size * size * 4);
  for (var i = 0; i < size * size; i++) {
    final v = rnd.nextInt(256);
    pixels[i * 4] = v;
    pixels[i * 4 + 1] = v;
    pixels[i * 4 + 2] = v;
    pixels[i * 4 + 3] = 255;
  }
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(pixels, size, size, ui.PixelFormat.rgba8888, done.complete);
  return done.future;
}

/// Kartu ayat desain "Bingkai": emerald pekat, bingkai garis tipis,
/// ayat Amiri Quran di tengah, terjemahan di bawahnya.
class AyahShareCard extends StatelessWidget {
  const AyahShareCard({
    super.key,
    required this.width,
    required this.format,
    required this.surahName,
    required this.surahNumber,
    required this.ayahNumber,
    required this.arabic,
    required this.translation,
    required this.layout,
    this.grain,
  });

  final double width;
  final ShareFormat format;
  final String surahName;
  final int surahNumber;
  final int ayahNumber;

  /// Teks Arab yang sudah melalui [glueWaqfMarks].
  final String arabic;

  /// Null kalau terjemahan disembunyikan.
  final String? translation;
  final ShareCardLayout layout;
  final ui.Image? grain;

  @override
  Widget build(BuildContext context) {
    final w = width;
    final h = w / format.aspect;
    final k = layout.scale;
    final hair = _hairThickness(w);
    final meta = _metaStyle(w);
    final tr = translation;

    return SizedBox(
      width: w,
      height: h,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topCenter,
                radius: 1.2,
                colors: const [Color(0xFF0A3A2B), Color(0xFF052419), Color(0xFF031A12)],
                stops: const [0, 0.6, 1],
                // Elips 120% lebar × 70% tinggi, seperti di prototipe.
                transform: _ScaleFromTop((0.7 * h) / (1.2 * w)),
              ),
            ),
          ),
          if (grain != null) CustomPaint(painter: _GrainPainter(grain!)),
          Positioned.fill(
            left: w * _frameInset,
            right: w * _frameInset,
            top: w * _frameInset,
            bottom: w * _frameInset,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: _ink.withValues(alpha: 0.16), width: hair),
                borderRadius: BorderRadius.circular(w * 0.02),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(w * _padX, w * _padTop, w * _padX, w * _padBottom),
            child: Column(
              children: [
                Text(surahName.toUpperCase(), style: meta, textScaler: TextScaler.noScaling, maxLines: 1, overflow: TextOverflow.ellipsis),
                SizedBox(height: w * _metaGap),
                Expanded(
                  child: Center(
                    // Pengaman: kalau tetap tidak muat (mestinya tidak terjadi), perkecil, jangan terpotong.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: layout.arabicWidth,
                            child: Text(
                              arabic,
                              textDirection: TextDirection.rtl,
                              textAlign: TextAlign.center,
                              textScaler: TextScaler.noScaling,
                              style: shareArabicStyle(w, format, k),
                            ),
                          ),
                          if (tr != null) ...[
                            SizedBox(height: w * _gapBase * k),
                            Container(width: w * 0.09, height: hair, color: _ink.withValues(alpha: 0.35)),
                            SizedBox(height: w * _gapBase * k),
                            SizedBox(
                              width: layout.translationWidth,
                              child: Text(tr, textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: shareTranslationStyle(w, format, k)),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(height: w * _metaGap),
                Text('$surahNumber : $ayahNumber', style: meta, textScaler: TextScaler.noScaling),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScaleFromTop extends GradientTransform {
  const _ScaleFromTop(this.sy);
  final double sy;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final cx = bounds.center.dx, top = bounds.top;
    return Matrix4.translationValues(cx, top, 0)
      ..multiply(Matrix4.diagonal3Values(1, sy, 1))
      ..multiply(Matrix4.translationValues(-cx, -top, 0));
  }
}

class _GrainPainter extends CustomPainter {
  _GrainPainter(this.image);
  final ui.Image image;

  @override
  void paint(Canvas canvas, Size size) {
    // Satu piksel noise = 1/360 lebar kartu (3 px pada gambar 1080 px).
    final unit = size.width / 360;
    final rect = Offset.zero & size;
    canvas.saveLayer(
      rect,
      Paint()
        ..blendMode = BlendMode.softLight
        ..color = const Color.fromRGBO(0, 0, 0, 0.16),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..filterQuality = FilterQuality.none
        ..shader = ImageShader(image, TileMode.repeated, TileMode.repeated, Matrix4.diagonal3Values(unit, unit, 1).storage),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GrainPainter old) => old.image != image;
}
