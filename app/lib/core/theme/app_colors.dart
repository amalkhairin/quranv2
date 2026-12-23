import 'package:flutter/material.dart';

/// Token warna Minimal Emerald, sama dengan mockup final.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.line,
    required this.primary,
    required this.onPrimary,
    required this.soft,
    required this.accent,
    required this.highlight,
    required this.flame,
    required this.flameLight,
    required this.flameSoft,
    required this.warn,
  });

  final Color bg;
  final Color surface;
  final Color ink;
  final Color muted;
  final Color line;
  final Color primary;
  final Color onPrimary;
  final Color soft;
  final Color accent;
  final Color highlight;
  final Color flame;
  final Color flameLight;
  final Color flameSoft;
  final Color warn;

  static const light = AppColors(
    bg: Color(0xFFF6F7F5),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF14201A),
    muted: Color(0xFF68726D),
    line: Color(0xFFE3E8E4),
    primary: Color(0xFF0E7A5A),
    onPrimary: Color(0xFFFFFFFF),
    soft: Color(0xFFE2F1E9),
    accent: Color(0xFFB48535),
    highlight: Color(0x2EB48535),
    flame: Color(0xFFE8772E),
    flameLight: Color(0xFFF5B53F),
    flameSoft: Color(0xFFFDF0E3),
    warn: Color(0xFFB45A1E),
  );

  static const dark = AppColors(
    bg: Color(0xFF0E1512),
    surface: Color(0xFF16201B),
    ink: Color(0xFFE4ECE7),
    muted: Color(0xFF8FA098),
    line: Color(0xFF24312A),
    primary: Color(0xFF3FBF8F),
    onPrimary: Color(0xFF062016),
    soft: Color(0x213FBF8F),
    accent: Color(0xFFD9B064),
    highlight: Color(0x2ED9B064),
    flame: Color(0xFFF28A3C),
    flameLight: Color(0xFFF8C454),
    flameSoft: Color(0x21F28A3C),
    warn: Color(0xFFF0A26A),
  );

  static AppColors of(BuildContext context) => Theme.of(context).extension<AppColors>()!;

  @override
  AppColors copyWith({
    Color? bg,
    Color? surface,
    Color? ink,
    Color? muted,
    Color? line,
    Color? primary,
    Color? onPrimary,
    Color? soft,
    Color? accent,
    Color? highlight,
    Color? flame,
    Color? flameLight,
    Color? flameSoft,
    Color? warn,
  }) {
    return AppColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      line: line ?? this.line,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      soft: soft ?? this.soft,
      accent: accent ?? this.accent,
      highlight: highlight ?? this.highlight,
      flame: flame ?? this.flame,
      flameLight: flameLight ?? this.flameLight,
      flameSoft: flameSoft ?? this.flameSoft,
      warn: warn ?? this.warn,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      line: Color.lerp(line, other.line, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      soft: Color.lerp(soft, other.soft, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      highlight: Color.lerp(highlight, other.highlight, t)!,
      flame: Color.lerp(flame, other.flame, t)!,
      flameLight: Color.lerp(flameLight, other.flameLight, t)!,
      flameSoft: Color.lerp(flameSoft, other.flameSoft, t)!,
      warn: Color.lerp(warn, other.warn, t)!,
    );
  }
}
