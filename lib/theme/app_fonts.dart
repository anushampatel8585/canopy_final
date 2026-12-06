import 'package:flutter/material.dart';

enum AppFontFamily {
  modernSans,
  cleanSans,
  rounded,
  elegant,
  serif,
  mono,
  bold,
  handwritten,
}

class AppFontOption {
  final AppFontFamily family;
  final String label;
  final TextStyle Function({FontWeight? fontWeight, FontStyle? fontStyle})
  builder;

  const AppFontOption({
    required this.family,
    required this.label,
    required this.builder,
  });
}

/// Central, extensible font registry.
///
/// All fonts are bundled with the app (assets/fonts, declared in pubspec.yaml,
/// SIL Open Font License 1.1 — see assets/fonts/licenses), so text renders
/// the same offline, in release builds, and without contacting any server.
///
/// To add a font: add its files + a `fonts:` entry in pubspec.yaml, then one
/// entry here. Every screen that uses AppFonts.style() picks it up.
class AppFonts {
  AppFonts._();

  /// Style for a bundled *variable* font: the weight axis is set explicitly
  /// so every requested weight renders as a true weight, not a faux-bold.
  static TextStyle Function({FontWeight? fontWeight, FontStyle? fontStyle})
  _variable(String family) {
    return ({fontWeight, fontStyle}) {
      final weight = fontWeight ?? FontWeight.w400;
      return TextStyle(
        fontFamily: family,
        fontWeight: weight,
        fontStyle: fontStyle,
        fontVariations: [FontVariation.weight(weight.value.toDouble())],
      );
    };
  }

  /// Style for a bundled family made of static files (one per weight/style).
  static TextStyle Function({FontWeight? fontWeight, FontStyle? fontStyle})
  _static(String family, {FontWeight? defaultWeight}) {
    return ({fontWeight, fontStyle}) => TextStyle(
      fontFamily: family,
      fontWeight: fontWeight ?? defaultWeight,
      fontStyle: fontStyle,
    );
  }

  static final Map<AppFontFamily, AppFontOption> registry = {
    AppFontFamily.modernSans: AppFontOption(
      family: AppFontFamily.modernSans,
      label: 'Inter',
      builder: _variable('Inter'),
    ),
    AppFontFamily.cleanSans: AppFontOption(
      family: AppFontFamily.cleanSans,
      label: 'Space Grotesk',
      builder: _variable('SpaceGrotesk'),
    ),
    AppFontFamily.rounded: AppFontOption(
      family: AppFontFamily.rounded,
      label: 'Condensed',
      builder: _variable('RobotoCondensed'),
    ),
    AppFontFamily.elegant: AppFontOption(
      family: AppFontFamily.elegant,
      label: 'Elegant',
      builder: _variable('CormorantGaramond'),
    ),
    AppFontFamily.serif: AppFontOption(
      family: AppFontFamily.serif,
      label: 'Serif',
      builder: _static('PTSerif'),
    ),
    AppFontFamily.mono: AppFontOption(
      family: AppFontFamily.mono,
      label: 'Mono',
      builder: _variable('JetBrainsMono'),
    ),
    AppFontFamily.bold: AppFontOption(
      family: AppFontFamily.bold,
      label: 'Bold',
      builder: _static('Poppins', defaultWeight: FontWeight.w700),
    ),
    AppFontFamily.handwritten: AppFontOption(
      family: AppFontFamily.handwritten,
      label: 'Soft / Handwritten',
      builder: _variable('Caveat'),
    ),
  };

  static TextStyle style(
    AppFontFamily family, {
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? fontSize,
    Color? color,
  }) {
    final option = registry[family] ?? registry[AppFontFamily.modernSans]!;
    return option
        .builder(fontWeight: fontWeight, fontStyle: fontStyle)
        .copyWith(fontSize: fontSize, color: color);
  }

  static String labelFor(AppFontFamily family) =>
      registry[family]?.label ?? 'Inter';
}
