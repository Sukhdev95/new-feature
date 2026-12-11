
import 'package:material_ui/material_ui.dart';
import '../screens/testkosh_theme.dart';
import '../services/language_service.dart';

// वर्तमान भाषा दिखाने वाला Single Toggle Button
class LanguageSelector extends StatelessWidget {
  const LanguageSelector({super.key});

  @override
  Widget build(BuildContext context) {
    final language = LanguageService.of(context);

    return OutlinedButton(
      onPressed: () {
        // वर्तमान भाषा के अनुसार दूसरी भाषा चुनें
        LanguageService.instance.setLanguage(
          language.isHindi ? 'en' : 'hi',
        );
      },
      style: OutlinedButton.styleFrom(
        foregroundColor: TestKoshPalette.primary,
        side: const BorderSide(color: TestKoshPalette.border),
        backgroundColor: TestKoshPalette.background,
        padding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 10,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.language_rounded, size: 18),
          const SizedBox(width: 8),
          Text(
            language.isHindi ? 'हिंदी' : 'English',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          const SizedBox(width: 5),
          const Icon(Icons.swap_horiz_rounded, size: 17),
        ],
      ),
    );
  }
}