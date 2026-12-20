import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'widgets/app_background.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'app_navigator.dart';
import 'localization/app_localizations.dart';
import 'screens/splash_screen.dart';
import 'services/firebase_service.dart';
import 'theme/app_theme.dart';
import 'widgets/app_toast.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The Arabic Quran font's licence, shown in the app's licences page.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      const ['Amiri Quran font'],
      await rootBundle.loadString('assets/fonts/AmiriQuran-OFL.txt'),
    );
  });
  try {
    // Playback notification + lock-screen controls for the recitation player.
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.vertexhand.ruqyahhealing.audio',
      androidNotificationChannelName: 'Recitation playback',
      androidNotificationOngoing: true,
    );
  } catch (e) {
    debugPrint('Audio background init note: $e');
  }
  try {
    await FirebaseService.initialize();
  } catch (e) {
    debugPrint('Initialization note: $e');
  }
  runApp(const RuqyahHealingApp());
}

class RuqyahHealingApp extends StatelessWidget {
  const RuqyahHealingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppTheme.themeModeNotifier,
      builder: (context, mode, child) {
        return ValueListenableBuilder<Locale>(
          valueListenable: AppLocalizations.currentLocaleNotifier,
          builder: (context, locale, child) {
            return MaterialApp(
              navigatorKey: appNavigatorKey,
              title: 'Ruqyah Healing',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: mode,
              locale: locale,
              supportedLocales: const [
                Locale('en'),
                Locale('bn'),
                Locale('ar'),
                Locale('ur'),
                Locale('id'),
              ],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              // Toasts live above the Navigator so they survive navigation.
              builder: (context, child) =>
                  AppToastHost(
                    child: BackgroundFadeScope.wrap(context, child),
                  ),
              home: const SplashScreen(),
            );
          },
        );
      },
    );
  }
}
