
import 'package:material_ui/material_ui.dart';

import 'test_category_screen.dart';

// Current Affairs के लिए स्वतंत्र Screen; Daily Quiz से अलग।
class CurrentAffairsScreen extends StatelessWidget {
  const CurrentAffairsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const TestCategoryScreen(
      testType: 'current_affairs',
      titleHindi: 'करेंट अफेयर्स',
      titleEnglish: 'Current Affairs',
      descriptionHindi: 'राजस्थान और राष्ट्रीय घटनाक्रम पर आधारित अभ्यास।',
      descriptionEnglish: 'Practice tests based on Rajasthan and national events.',
      icon: Icons.newspaper_rounded,
    );
  }
}
