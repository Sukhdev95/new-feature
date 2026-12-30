
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../app_navigation.dart';
import '../screens/notifications_screen.dart';
import 'daily_reminder.dart';

// TestKosh Firebase Cloud Messaging Service
class FcmService {
  FcmService._();

  static final FcmService instance = FcmService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final SupabaseClient _supabase = Supabase.instance.client;

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  // एक ही App Session में बार-बार Listener Register होने से रोकें।
  bool _initialized = false;
  bool _initializing = false;
  bool _pendingNotificationNavigation = false;

  // TestKosh Notification Channel
  static const AndroidNotificationChannel notificationChannel =
      AndroidNotificationChannel(
    'testkosh_announcements',
    'TestKosh Announcements',
    description: 'TestKosh की जरूरी सूचनाएँ और घोषणाएँ',
    importance: Importance.high,
  );

  // Firebase और Local Notification Setup
  Future<void> initialize() async {
    if (_initializing) return;
    // Logout के बाद दोबारा Login होने पर Token नए User से map करें।
    if (_initialized) {
      try {
        // Backend अभी legacy FCM registration token ही स्वीकार करता है।
        // FID पर migration में Edge Function और student_devices schema भी बदलेंगे।
        // ignore: deprecated_member_use
        final token = await _messaging.getToken();
        if (token != null && token.isNotEmpty) await saveDeviceToken(token);
      } catch (error) {
        debugPrint('FCM Token Refresh After Login Error: $error');
      }
      return;
    }

    _initializing = true;

    try {
      // Android Notification Permission माँगें।
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      debugPrint(
        'FCM Notification Permission: ${settings.authorizationStatus}',
      );

      // Android Notification के लिए मौजूदा App Launcher Icon इस्तेमाल करें।
      const initializationSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );

      await _localNotifications.initialize(
        settings: initializationSettings,
        onDidReceiveNotificationResponse: (_) {
          _pendingNotificationNavigation = true;
          consumePendingNotificationNavigation();
        },
      );

      // App बंद होने पर Local Notification tap से खुला हो तो उसे भी संभालें।
      final localLaunch = await _localNotifications.getNotificationAppLaunchDetails();
      if (localLaunch?.didNotificationLaunchApp ?? false) {
        _pendingNotificationNavigation = true;
      }

      // Android Notification Channel बनाएँ।
      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      await androidPlugin?.createNotificationChannel(notificationChannel);
      await scheduleDailyReminder();

      // Foreground Notification Listener
      FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
        debugPrint('Foreground Notification Received');

        final title = message.notification?.title ??
            message.data['title']?.toString() ??
            'TestKosh';

        final body = message.notification?.body ??
            message.data['body']?.toString() ??
            'नई सूचना उपलब्ध है।';

        await showLocalNotification(title, body);
      });

      // Notification पर Tap करने पर।
      FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

      // App बंद होने पर Notification Tap करके खोलने की स्थिति।
      final initialMessage = await _messaging.getInitialMessage();

      if (initialMessage != null) {
        _pendingNotificationNavigation = true;
      }

      // Backend legacy FCM token पर निर्भर है; FID migration अलग coordinated change होगा।
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();

      if (token != null && token.isNotEmpty) {
        debugPrint('FCM Token Received Successfully');
        await saveDeviceToken(token);
      } else {
        debugPrint('FCM Token अभी प्राप्त नहीं हुआ।');
      }

      // Token Refresh होने पर Database Update करें।
      // ignore: deprecated_member_use
      _messaging.onTokenRefresh.listen((newToken) async {
        debugPrint('FCM Token Refreshed');
        await saveDeviceToken(newToken);
      });

      _initialized = true;
      debugPrint('FCM Initialization Completed');

    } catch (error, stackTrace) {
      debugPrint('FCM Initialization Error: $error');
      debugPrint('FCM Initialization StackTrace: $stackTrace');
    } finally {
      _initializing = false;
    }
  }

  // Notification tap पर Student को Notifications Screen तक पहुँचाएँ।
  void _handleNotificationTap(RemoteMessage message) {
    debugPrint('Notification Opened: ${message.messageId}');
    _pendingNotificationNavigation = true;
    consumePendingNotificationNavigation();
  }

  // Login/Home navigation पूरी होने के बाद pending tap खोलें।
  void consumePendingNotificationNavigation() {
    if (!_pendingNotificationNavigation || _supabase.auth.currentUser == null) return;
    final navigator = testKoshNavigatorKey.currentState;
    if (navigator == null) return;
    _pendingNotificationNavigation = false;
    navigator.push(MaterialPageRoute<void>(
      builder: (_) => const NotificationsScreen(),
    ));
  }

  // Foreground Local Notification दिखाएँ।
  Future<void> showLocalNotification(
    String title,
    String body,
  ) async {
    try {
      const androidDetails = AndroidNotificationDetails(
        'testkosh_announcements',
        'TestKosh Announcements',
        channelDescription: 'TestKosh की जरूरी सूचनाएँ और घोषणाएँ',
        importance: Importance.high,
        priority: Priority.high,
      );

      const notificationDetails = NotificationDetails(
        android: androidDetails,
      );

      await _localNotifications.show(
        id: DateTime.now().millisecondsSinceEpoch.remainder(2147483647),
        title: title,
        body: body,
        notificationDetails: notificationDetails,
      );
    } catch (error) {
      debugPrint('Local Notification Error: $error');
    }
  }

  // Device Token को Supabase में Save करें।
  Future<void> saveDeviceToken(String token) async {
    try {
      final user = _supabase.auth.currentUser;

      // Login User नहीं है तो Token Save नहीं करें।
      if (user == null) {
        debugPrint('FCM Token Save नहीं हुआ: Student Login नहीं है।');
        return;
      }

      debugPrint('Saving FCM Token for User: ${user.id}');

      await _supabase.from('student_devices').upsert(
        {
          'user_id': user.id,
          'fcm_token': token,
          'platform': kIsWeb ? 'web' : (Platform.isAndroid ? 'android' : 'ios'),
          'last_seen_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'fcm_token',
      );

      debugPrint('FCM Device Token Saved Successfully');

    } catch (error, stackTrace) {
      debugPrint('FCM Token Save Error: $error');
      debugPrint('FCM Token Save StackTrace: $stackTrace');
    }
  }

  // Logout के समय Device Token हटाएँ।
  Future<void> removeDeviceToken() async {
    try {
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();

      if (token == null) return;

      await _supabase
          .from('student_devices')
          .delete()
          .eq('fcm_token', token);

      debugPrint('FCM Device Token Removed');

    } catch (error) {
      debugPrint('FCM Token Remove Error: $error');
    }
  }
}