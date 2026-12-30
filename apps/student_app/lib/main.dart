
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Firebase Packages
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'screens/testkosh_theme.dart';

// Firebase की Android और Web Configuration
import 'firebase_options.dart';

import 'screens/splash_screen.dart';
import 'app_navigation.dart';
import 'services/language_service.dart';
import 'services/theme_service.dart';
import 'screens/reset_password.dart';

// Background में आने वाली FCM Notification Handle करने का Function
// यह Function main() के बाहर होना जरूरी है।
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  // Background में भी सही Firebase Configuration Initialize करें।
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  debugPrint('Background Notification ID: ${message.messageId}');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Android और Web दोनों के लिए Firebase Initialize करें।
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  if (!kIsWeb) {
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  }

  // Android में Background Notification Handler Register करें।
  // Web पर अभी FCM Background Handler Register नहीं करेंगे।
  if (!kIsWeb) {
    FirebaseMessaging.onBackgroundMessage(
      firebaseMessagingBackgroundHandler,
    );
  }

  // पहले से चुनी हुई भाषा Load करें।
  await LanguageService.instance.init();

  // पहले से चुनी हुई Theme (Light / Dark / System) Load करें।
  await ThemeService.instance.init();


  // Supabase Initialization (--dart-define se override kar sakte hain)
  const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://jwqjtzmafjrsgszksekc.supabase.co',
  );
  const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_AcEvoHJvZhNSNsFdgOpAIw_6u5I8KhJ',
  );
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );

  listenForPasswordRecovery();
  runApp(const TestKoshApp());
}

class TestKoshApp extends StatelessWidget {
  const TestKoshApp({super.key});

  static const navy = TestKoshPalette.primary;
  static const orange = TestKoshPalette.accent;

  @override
  Widget build(BuildContext context) {
    final languageService = LanguageService.instance;
    final themeService = ThemeService.instance;

    // Language या Theme बदलने पर MaterialApp को Refresh करें।
    return AnimatedBuilder(
      animation: Listenable.merge([languageService, themeService]),
      builder: (context, child) {
        return LanguageScope(
          notifier: languageService,
          child: MaterialApp(
            navigatorKey: testKoshNavigatorKey,
            debugShowCheckedModeBanner: false,
            title: 'TestKosh',
            // Light aur Dark dono theme ek hi jagah (testkosh_theme.dart) se.
            theme: buildTestKoshTheme(Brightness.light),
            darkTheme: buildTestKoshTheme(Brightness.dark),
            // User ki chuni hui theme (Light / Dark / System).
            themeMode: themeService.mode,
            home: const SplashScreen(),
          ),
        );
      },
    );
  }
}