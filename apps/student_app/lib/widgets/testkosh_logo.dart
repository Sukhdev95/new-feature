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

    // Sirf emblem dikhane ke liye logo ke upper portion ko crop karein.
    return SizedBox(
      width: size,
      height: size,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minWidth: size * 1.7,
          maxWidth: size * 1.7,
          minHeight: size * 1.7,
          maxHeight: size * 1.7,
          child: Image.asset(
            'assets/images/testkosh_student_logo.png',
            width: size * 1.7,
            height: size * 1.7,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}