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

    // Approved PNG (887x887) mein emblem y=125..480 par hai aur wordmark y=490 se start hota hai.
    // Pehle y=483 (0.5445) ke niche wordmark ko clip karein, phir upar ka blank margin (y=0..120)
    // hatakar emblem ko vertically center dikhayein — koi text edge niche nahi dikhega.
    final renderWidth = size * 1.28;
    return SizedBox(
      width: renderWidth,
      height: size,
      child: Center(
        child: ClipRect(
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 0.752,
            child: ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: 0.5445,
                child: Image.asset(
                  'assets/images/testkosh_student_logo.png',
                  width: renderWidth,
                  fit: BoxFit.fitWidth,
                  semanticLabel: 'TestKosh',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}