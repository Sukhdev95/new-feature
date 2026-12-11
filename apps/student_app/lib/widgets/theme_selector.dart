import 'package:material_ui/material_ui.dart';
import '../screens/testkosh_theme.dart';
import '../services/language_service.dart';
import '../services/theme_service.dart';

// Light / Dark / System चुनने वाला 3-option Selector
class ThemeSelector extends StatelessWidget {
  const ThemeSelector({super.key});

  @override
  Widget build(BuildContext context) {
    final language = LanguageService.of(context);
    final themeService = ThemeService.instance;

    return ListenableBuilder(
      listenable: themeService,
      builder: (context, _) {
        final options = <(ThemeMode, IconData, String)>[
          (
            ThemeMode.light,
            Icons.light_mode_rounded,
            language.text(hi: 'लाइट', en: 'Light'),
          ),
          (
            ThemeMode.dark,
            Icons.dark_mode_rounded,
            language.text(hi: 'डार्क', en: 'Dark'),
          ),
          (
            ThemeMode.system,
            Icons.brightness_auto_rounded,
            language.text(hi: 'सिस्टम', en: 'System'),
          ),
        ];

        return Row(
          children: [
            for (final option in options) ...[
              Expanded(
                child: _ThemeOption(
                  icon: option.$2,
                  label: option.$3,
                  selected: themeService.mode == option.$1,
                  onTap: () => themeService.setMode(option.$1),
                ),
              ),
              if (option.$1 != ThemeMode.system) const SizedBox(width: 8),
            ],
          ],
        );
      },
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final foreground = selected ? tk.onPrimary : tk.textSecondary;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? tk.primary : tk.surfaceSoft,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? tk.primary : tk.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: foreground),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: foreground,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}