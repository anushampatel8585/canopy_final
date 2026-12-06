import 'package:flutter/painting.dart';
import 'dart:io';

import 'package:canopy/theme/app_fonts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final pubspec = File('pubspec.yaml').readAsStringSync();

  test('google_fonts (runtime font download) is no longer a dependency', () {
    expect(pubspec.contains('google_fonts'), isFalse);
  });

  test('every selectable font family is declared in pubspec.yaml', () {
    for (final family in AppFontFamily.values) {
      final style = AppFonts.style(family);
      expect(style.fontFamily, isNotNull, reason: '$family has no font family');
      expect(
        pubspec,
        contains('- family: ${style.fontFamily}'),
        reason: '${style.fontFamily} is not registered as a bundled font',
      );
    }
  });

  test(
    'every font asset listed in pubspec.yaml exists and looks like a TrueType file',
    () {
      final paths = RegExp(
        r'asset: (assets/fonts/[^\s]+\.ttf)',
      ).allMatches(pubspec).map((m) => m.group(1)!).toSet();
      expect(paths, isNotEmpty);
      for (final path in paths) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: '$path is missing');
        final header = file.openSync().readSync(4);
        expect(header, [0, 1, 0, 0], reason: '$path is not a TrueType font');
      }
    },
  );

  test('an OFL licence file ships for every bundled family', () {
    for (final name in [
      'inter',
      'spacegrotesk',
      'robotocondensed',
      'cormorantgaramond',
      'ptserif',
      'jetbrainsmono',
      'poppins',
      'caveat',
    ]) {
      final file = File('assets/fonts/licenses/OFL-$name.txt');
      expect(file.existsSync(), isTrue, reason: 'licence for $name is missing');
      expect(file.readAsStringSync(), contains('SIL OPEN FONT LICENSE'));
    }
  });

  test('variable fonts request the exact weight axis; static fonts do not', () {
    final inter = AppFonts.style(
      AppFontFamily.modernSans,
      fontWeight: FontWeight.w600,
    );
    expect(inter.fontVariations!.single.axis, 'wght');
    expect(inter.fontVariations!.single.value, 600);
    expect(AppFonts.style(AppFontFamily.serif).fontVariations, isNull);
    expect(AppFonts.style(AppFontFamily.bold).fontWeight, FontWeight.w700);
  });
}
