import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app_navigation.dart';
import '../services/language_service.dart';

StreamSubscription<AuthState>? _recoverySubscription;

// Reset Email का link खुलने पर नया Password वाली Screen दिखाएँ।
void listenForPasswordRecovery() {
  _recoverySubscription?.cancel();
  _recoverySubscription =
      Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
    if (data.event != AuthChangeEvent.passwordRecovery) return;
    // App अभी खुल रही हो तो Navigator बनने तक अधिकतम 5 सेकंड रुकें।
    var attempts = 0;
    while (testKoshNavigatorKey.currentState == null && attempts < 25) {
      attempts++;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    final navigator = testKoshNavigatorKey.currentState;
    if (navigator == null) return;
    navigator.push(
      MaterialPageRoute(builder: (_) => const ResetPasswordScreen()),
    );
  }, onError: (Object error) => debugPrint('RECOVERY ERROR: $error'));
}

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final language = LanguageService.of(context);
    final password = _first.text;
    if (password.length < 6 || password != _second.text) {
      setState(() => _error = language.text(
            hi: 'कम से कम 6 अक्षर रखें और दोनों password एक जैसे हों।',
            en: 'Use at least 6 characters and make both passwords match.',
          ));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.updateUser(UserAttributes(password: password));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(language.text(hi: 'Password बदल गया।', en: 'Password updated.')),
      ));
      Navigator.of(context).pop();
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = language.text(hi: 'दोबारा कोशिश करें।', en: 'Please try again.'));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = LanguageService.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(language.text(hi: 'नया Password', en: 'New password'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _first,
            obscureText: true,
            decoration: InputDecoration(labelText: language.text(hi: 'नया Password', en: 'New password')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _second,
            obscureText: true,
            decoration: InputDecoration(labelText: language.text(hi: 'दोबारा लिखें', en: 'Confirm password')),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(language.text(hi: 'Save करें', en: 'Save')),
          ),
        ],
      ),
    );
  }
}