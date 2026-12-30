import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../screens/auth_screen.dart';
import '../services/language_service.dart';

// पुष्टि लेकर Server से Account Delete करें।
Future<void> confirmAndDeleteAccount(BuildContext context) async {
  final language = LanguageService.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final messenger = ScaffoldMessenger.of(context);
  var typed = '';

  final ok = await showDialog<bool>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) => AlertDialog(
        title: Text(language.text(hi: 'खाता हमेशा के लिए हटाएँ?', en: 'Delete account permanently?')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(language.text(
              hi: 'आपकी प्रोफ़ाइल, बुकमार्क और प्रगति हट जाएगी। टेस्ट के अंक बिना पहचान के रह सकते हैं। इसे वापस नहीं किया जा सकता।\n\nपुष्टि के लिए DELETE लिखें।',
              en: 'Your profile, bookmarks and progress will be removed. Test scores may be kept without your identity. This cannot be undone.\n\nType DELETE to confirm.',
            )),
            TextField(autofocus: true, onChanged: (v) => setState(() => typed = v.trim())),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(language.text(hi: 'रद्द करें', en: 'Cancel'))),
          FilledButton(
            onPressed: typed == 'DELETE' ? () => Navigator.pop(dialog, true) : null,
            child: Text(language.text(hi: 'खाता हटाएँ', en: 'Delete')),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return;

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => const PopScope(canPop: false, child: Center(child: CircularProgressIndicator())),
  );

  final supabase = Supabase.instance.client;
  try {
    await supabase.functions.invoke('delete-account', body: {'confirm': true});
  } catch (error) {
    debugPrint('DELETE ACCOUNT ERROR: $error');
    final details = error is FunctionException ? error.details : null;
    final code = details is Map ? details['code'] : null;
    final needsLogin = code == 'RECENT_AUTH_REQUIRED';
    final isDisabled = code == 'ACCOUNT_DELETION_DISABLED';
    navigator.pop();
    messenger.showSnackBar(SnackBar(
      content: Text(needsLogin
          ? language.text(
              hi: 'सुरक्षा के लिए Logout करके दोबारा Login करें, फिर 15 मिनट के अंदर खाता हटाएँ।',
              en: 'For security, log out, log in again and delete within 15 minutes.')
          : isDisabled
              ? language.text(
                  hi: 'खाता हटाने की सेवा अभी अस्थायी रूप से बंद है। सहायता के लिए testkosh.app@gmail.com पर लिखें।',
                  en: 'Account deletion is temporarily unavailable. Contact testkosh.app@gmail.com for help.')
              : language.text(
                  hi: 'खाता नहीं हट सका। बाद में कोशिश करें या testkosh.app@gmail.com पर लिखें।',
                  en: 'Could not delete the account. Try later or write to testkosh.app@gmail.com.')),
    ));
    return;
  }

  // Server पर खाता हट चुका है; Phone की सफ़ाई में Error आए तो भी आगे बढ़ें।
  try {
    await FlutterLocalNotificationsPlugin().cancel(id: 7001);
    await supabase.auth.signOut(scope: SignOutScope.local);
  } catch (_) {}
  navigator.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const AuthScreen()),
    (route) => false,
  );
}