import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// flutter_test renders every glyph with a very wide fallback font unless the
/// real fonts are loaded, which makes overflow tests misleading. Call this in
/// `setUpAll` of layout tests so they measure text like the real app does.
Future<void> loadAppFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  const files = <String, String>{
    'Inter': 'assets/fonts/Inter-Variable.ttf',
    'SpaceGrotesk': 'assets/fonts/SpaceGrotesk-Variable.ttf',
    'RobotoCondensed': 'assets/fonts/RobotoCondensed-Variable.ttf',
    'JetBrainsMono': 'assets/fonts/JetBrainsMono-Variable.ttf',
  };
  for (final entry in files.entries) {
    final loader = FontLoader(entry.key)..addFont(rootBundle.load(entry.value));
    await loader.load();
  }
}
