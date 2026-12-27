
//import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

// पूरे App के लिए एक ही Language Service इस्तेमाल होगी।
class LanguageService extends ChangeNotifier {
  LanguageService._();

  static final LanguageService instance = LanguageService._();

  Locale _locale = const Locale('en');

  Locale get locale => _locale;

  String get languageCode => _locale.languageCode;

  bool get isHindi => _locale.languageCode == 'hi';

  // App शुरू होने पर पहले से Save की गई भाषा पढ़ें।
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();

    final savedLanguage = prefs.getString('app_language') ?? 'en';

    _locale = Locale(savedLanguage == 'en' ? 'en' : 'hi');
  }

  // User की चुनी हुई भाषा Save और Apply करें।
  Future<void> setLanguage(String languageCode) async {
    if (languageCode != 'hi' && languageCode != 'en') return;

    if (_locale.languageCode == languageCode) return;

    _locale = Locale(languageCode);

    // सभी Language-dependent Widgets को Refresh करें।
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_language', languageCode);
  }

  // एक ही जगह से Hindi या English Text प्राप्त करें।
  String text({
    required String hi,
    required String en,
  }) {
    return isHindi ? hi : en;
  }

  // किसी भी Screen से Language Service प्राप्त करें।
  static LanguageService of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LanguageScope>();

    assert(scope != null, 'LanguageScope not found in widget tree');

    return scope!.notifier!;
  }
}

// यह Widget Language Change होने पर जुड़े हुए Widgets को Refresh करता है।
class LanguageScope extends InheritedNotifier<LanguageService> {
  const LanguageScope({
    super.key,
    required LanguageService notifier,
    required super.child,
  }) : super(notifier: notifier);
}
