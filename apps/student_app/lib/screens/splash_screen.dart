import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Firebase Push Notification Service
import '../services/fcm_service.dart';

import 'auth_screen.dart';
import 'home_screen.dart';

// Android के native launch logo के बाद सीधे सही screen (Home या Login) दिखाएँ,
// ताकि दोबारा दूसरी splash screen न दिखे और app तुरंत खुले।
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
    bool _isLoggedIn = false;

  Future<void> _checkForUpdate() async {
    if (kIsWeb) return;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability == UpdateAvailability.updateAvailable &&
          info.immediateUpdateAllowed) {
        await InAppUpdate.performImmediateUpdate();
      }
    } catch (error) {
      debugPrint('UPDATE CHECK: $error');
    }
  }

  @override
  void initState() {
    super.initState();
    _checkForUpdate();
    try {
      _isLoggedIn = Supabase.instance.client.auth.currentUser != null;
    } catch (_) {
      // Widget tests में Supabase initialized न होने पर सुरक्षित fallback
      _isLoggedIn = false;
    }

    if (_isLoggedIn) {
      _initializeNotificationsInBackground();
    }
  }

  Future<void> _initializeNotificationsInBackground() async {
    await FcmService.instance.initialize();
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FcmService.instance.consumePendingNotificationNavigation();
    });
  }

  @override
  Widget build(BuildContext context) {
    return _isLoggedIn ? const HomeScreen() : const AuthScreen();
  }
}