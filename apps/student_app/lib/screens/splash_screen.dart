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
  late final bool _isLoggedIn;

  @override
  void initState() {
    super.initState();
    _isLoggedIn = Supabase.instance.client.auth.currentUser != null;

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