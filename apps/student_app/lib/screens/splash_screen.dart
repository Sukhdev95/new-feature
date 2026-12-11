import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'testkosh_theme.dart';

// Firebase Push Notification Service
import '../services/fcm_service.dart';

import '../widgets/testkosh_logo.dart';
import 'auth_screen.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();

    // Splash Screen के बाद Login Status चेक करें
    checkLoginStatus();
  }

  // पहले से Login विद्यार्थी को सीधे Home Screen पर भेजें
  Future<void> checkLoginStatus() async {
    await Future.delayed(const Duration(seconds: 2));

    // Widget बंद हो चुका हो तो आगे काम न करें
    if (!mounted) return;

    // Supabase से वर्तमान Login User प्राप्त करें
    final user = Supabase.instance.client.auth.currentUser;

    // Login User मौजूद है तो पहले FCM Initialize करें
    if (user != null) {
      // पुराने Login विद्यार्थी का Device Token Firebase से प्राप्त करके
      // Supabase में Save/Update किया जाएगा।
      await FcmService.instance.initialize();
    }

    // Widget बंद हो चुका हो तो आगे काम न करें
    if (!mounted) return;

    // Login User के अनुसार अगली Screen चुनें
    final Widget nextScreen = user != null
        ? const HomeScreen()
        : const AuthScreen();

    // अगली Screen पर जाएँ
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => nextScreen,
      ),
    );

    // Cold-start notification tap को Home Screen खुलने के बाद consume करें।
    if (user != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        FcmService.instance.consumePendingNotificationNavigation();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tk;

    return Scaffold(
      backgroundColor: colors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo में tagline पहले से है, इसलिए नीचे दोबारा न दिखाएँ।
              Container(
                width: 280,
                height: 280,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: colors.border,
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.10),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: const TestKoshLogo(
                  size: 250,
                  light: false,
                ),
              ),
              const SizedBox(height: 52),
              SizedBox(
                height: 25,
                width: 25,
                child: CircularProgressIndicator(
                  color: colors.accent,
                  strokeWidth: 2.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}