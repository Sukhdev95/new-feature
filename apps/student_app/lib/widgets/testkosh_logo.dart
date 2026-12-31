import 'package:material_ui/material_ui.dart';

// TestKosh ka approved PNG brand logo.
class TestKoshLogo extends StatelessWidget {
  final double size;
  final bool showText;
  final bool light;

  const TestKoshLogo({
    super.key,
    this.size = 55,
    this.showText = true,
    this.light = false,
  });

  @override
  Widget build(BuildContext context) {
    // Approved Student logo ki brand colours hamesha same rakhein.
    if (showText) {
      return Image.asset(
        'assets/images/testkosh_student_logo.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        semanticLabel: 'TestKosh - Prepare Smart. Achieve More.',
      );
    }

    // Home AppBar ke liye dedicated cropped emblem PNG (sirf emblem, bina text).
    return Image.asset(
      'assets/images/testkosh_student_emblem.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: 'TestKosh',
    );
  }
}
