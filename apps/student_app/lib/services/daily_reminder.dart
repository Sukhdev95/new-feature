import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'language_service.dart';

// हर बार App खुलने पर 24 घंटे की गिनती दोबारा शुरू होती है,
// इसलिए Reminder तभी आएगा जब Student एक दिन App न खोले।
Future<void> scheduleDailyReminder() async {
  if (kIsWeb) return;
  try {
    final language = LanguageService.instance;
    await FlutterLocalNotificationsPlugin().periodicallyShow(
      id: 7001,
      title: 'TestKosh',
      body: language.text(
        hi: 'आज का अभ्यास बाकी है। एक टेस्ट दें!',
        en: "Today's practice is waiting. Take a test!",
      ),
      repeatInterval: RepeatInterval.daily,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reminder',
          'Daily Reminder',
          importance: Importance.defaultImportance,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  } catch (error) {
    debugPrint('REMINDER ERROR: $error');
  }
}