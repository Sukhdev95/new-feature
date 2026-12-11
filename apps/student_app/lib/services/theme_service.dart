import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

// पूरे App की Light / Dark / System theme चुनने के लिए Service।
// LanguageService की तरह ही चलती है: चुनाव Save रहता है।
class ThemeService extends ChangeNotifier {
  ThemeService._();

  static final ThemeService instance = ThemeService._();

  static const _prefsKey = 'app_theme_mode';

  // पहली बार में Phone की setting (System) follow होगी।
  ThemeMode _mode = ThemeMode.system;

  ThemeMode get mode => _mode;

  // App शुरू होने पर पहले से Save की गई theme पढ़ें।
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();

    switch (prefs.getString(_prefsKey)) {
      case 'light':
        _mode = ThemeMode.light;
        break;
      case 'dark':
        _mode = ThemeMode.dark;
        break;
      default:
        _mode = ThemeMode.system;
    }
  }

  // User की चुनी हुई theme Apply और Save करें।
  Future<void> setMode(ThemeMode mode) async {
    // Preference पहले save करें, फिर App को नई Theme पर rebuild करें।
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, mode.name);

    // Same option दोबारा tap होने पर भी listeners को refresh करें।
    _mode = mode;
    notifyListeners();
  }
}