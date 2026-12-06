import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'config/app_config.dart';
import 'services/habit_repository.dart';
import 'services/notification_service.dart';
import 'services/settings_service.dart';
import 'theme/app_theme.dart';
import 'screens/main_navigation.dart';
import 'screens/tutorial_screen.dart';

/// Shows the bundled fonts' SIL OFL licences on the licenses page.
void _registerFontLicenses() {
  const fonts = {
    'inter': 'Inter',
    'spacegrotesk': 'Space Grotesk',
    'robotocondensed': 'Roboto Condensed',
    'cormorantgaramond': 'Cormorant Garamond',
    'ptserif': 'PT Serif',
    'jetbrainsmono': 'JetBrains Mono',
    'poppins': 'Poppins',
    'caveat': 'Caveat',
  };
  LicenseRegistry.addLicense(() async* {
    for (final entry in fonts.entries) {
      final text = await rootBundle.loadString(
        'assets/fonts/licenses/OFL-${entry.key}.txt',
      );
      yield LicenseEntryWithLineBreaks([entry.value], text);
    }
  });
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _registerFontLicenses();

  // No crash-reporting service is used (privacy-first), so make sure
  // framework and async errors are at least logged instead of lost silently.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('Flutter error: ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Unhandled error: $error\n$stack');
    return true;
  };

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.black,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarColor: Colors.black,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarDividerColor: Colors.black,
      systemNavigationBarContrastEnforced: false,
    ),
  );

  runApp(const CanopyApp());
}

class CanopyApp extends StatefulWidget {
  const CanopyApp({super.key});

  @override
  State<CanopyApp> createState() => _CanopyAppState();
}

class _CanopyAppState extends State<CanopyApp> {
  late final Future<void> _startupFuture;

  @override
  void initState() {
    super.initState();
    _startupFuture = _initializeStartup();
  }

  Future<void> _initializeStartup() async {
    await SettingsService().init();
    await NotificationService().init();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => HabitRepository()..load(),
      child: MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        themeMode: ThemeMode.dark,
        home: FutureBuilder<void>(
          future: _startupFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              debugPrint('Startup failed: ${snapshot.error}');
              return Scaffold(
                backgroundColor: Colors.black,
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'CANOPY could not finish starting.\nPlease close and reopen the app.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              );
            }

            if (snapshot.connectionState != ConnectionState.done) {
              return const Scaffold(
                backgroundColor: Colors.black,
                body: SizedBox.expand(),
              );
            }

            return const _AppRoot();
          },
        ),
      ),
    );
  }
}

/// Shows the first-launch walkthrough once, then the real app.
class _AppRoot extends StatefulWidget {
  const _AppRoot();

  @override
  State<_AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<_AppRoot> {
  late bool _showTutorial = !SettingsService().tutorialSeen;

  Future<void> _finishTutorial() async {
    // Hide first so a slow/failed save can never trap the user in the tour.
    setState(() => _showTutorial = false);
    try {
      await SettingsService().setTutorialSeen(true);
    } catch (e) {
      debugPrint('Could not remember that the tutorial was seen: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return _showTutorial
        ? TutorialScreen(onFinished: _finishTutorial)
        : const MainNavigation();
  }
}
