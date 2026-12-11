import 'package:material_ui/material_ui.dart';
import 'testkosh_theme.dart';

import 'test_screen.dart';

// टेस्ट शुरू होने से पहले विद्यार्थी को सभी जरूरी जानकारी दिखाएँ।
class TestInstructionsScreen extends StatelessWidget {
  final String testId;
  final String testTitle;
  final String examName;
  final String description;
  final int durationMinutes;
  final int totalQuestions;
  final int totalMarks;
  final bool negativeMarking;
  final double negativeMarks;
  // पुराने / Unclassified Tests के लिए ये दोनों fields optional हैं।
  final String testType;
  final String testTitleEnglish;
  final List<String> originalExamLabels;

  const TestInstructionsScreen({
    super.key,
    required this.testId,
    required this.testTitle,
    required this.examName,
    required this.description,
    required this.durationMinutes,
    required this.totalQuestions,
    required this.totalMarks,
    required this.negativeMarking,
    required this.negativeMarks,
    this.testType = '',
    this.testTitleEnglish = '',
    this.originalExamLabels = const [],
  });

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final navy = tk.primary;
    final blue = tk.primary;
    final orange = tk.accent;
    final background = tk.background;

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        title: Text(
          'Test Instructions / टेस्ट निर्देश',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        backgroundColor: context.tk.surface,
        foregroundColor: navy,
        elevation: 0,
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
        children: [
          // Test का मुख्य परिचय।
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [navy, blue],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: navy.withValues(alpha: 0.16),
                  blurRadius: 16,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      height: 42,
                      width: 42,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        Icons.assignment_rounded,
                        color: Colors.white,
                        size: 23,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        examName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 17),
                Text(
                  testTitle,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    height: 1.3,
                  ),
                ),
                if (testTitleEnglish.trim().isNotEmpty && testTitleEnglish != testTitle) ...[
                  const SizedBox(height: 5),
                  Text(testTitleEnglish, style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
                ],
                if (testType.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Text(
                      _testTypeLabel(testType),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
                if (description.trim().isNotEmpty) ...[
                  const SizedBox(height: 13),
                  Text(
                    description,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ],
                if (originalExamLabels.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.history_edu_rounded,
                          color: tk.accent,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Original Exam / मूल परीक्षा: '
                            '${originalExamLabels.join(', ')}',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              height: 1.45,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 23),

          _sectionHeading(
            'Test Overview',
            'टेस्ट की मुख्य जानकारी',
            tk: tk,
          ),
          const SizedBox(height: 12),

          // तीन जरूरी Test Metrics एक साथ दिखाएँ।
          Row(
            children: [
              Expanded(
                child: _infoCard(
                  tk: tk,
                  icon: Icons.help_outline_rounded,
                  value: '$totalQuestions',
                  label: 'Questions',
                  hindiLabel: 'प्रश्न',
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _infoCard(
                  tk: tk,
                  icon: Icons.timer_outlined,
                  value: '$durationMinutes',
                  label: 'Minutes',
                  hindiLabel: 'मिनट',
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _infoCard(
                  tk: tk,
                  icon: Icons.stars_rounded,
                  value: '$totalMarks',
                  label: 'Total Marks',
                  hindiLabel: 'कुल अंक',
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),

          _sectionHeading(
            'Important Instructions',
            'महत्वपूर्ण निर्देश',
            tk: tk,
          ),
          const SizedBox(height: 12),

          _instructionTile(
            tk: tk,
            number: '01',
            title: 'Timer starts when the test opens.',
            subtitle: 'टेस्ट शुरू होते ही Timer चालू हो जाएगा।',
            icon: Icons.timer_rounded,
          ),
          _instructionTile(
            tk: tk,
            number: '02',
            title: 'Read each question carefully before answering.',
            subtitle: 'उत्तर चुनने से पहले प्रत्येक प्रश्न ध्यान से पढ़ें।',
            icon: Icons.menu_book_rounded,
          ),
          _instructionTile(
            tk: tk,
            number: '03',
            title: 'Use Previous and Next to move between questions.',
            subtitle: 'प्रश्न बदलने के लिए Previous और Next का उपयोग करें।',
            icon: Icons.swap_horiz_rounded,
          ),
          _instructionTile(
            tk: tk,
            number: '04',
            title: 'You can mark a question for review.',
            subtitle: 'बाद में देखने के लिए प्रश्न को Review में Mark कर सकते हैं।',
            icon: Icons.bookmark_add_outlined,
          ),
          _instructionTile(
            tk: tk,
            number: '05',
            title: 'Review your answers before submitting the test.',
            subtitle: 'Test Submit करने से पहले अपने उत्तर जाँच लें।',
            icon: Icons.fact_check_outlined,
          ),
          _instructionTile(
            tk: tk,
            number: '06',
            title: 'After submission, answers cannot be changed.',
            subtitle: 'Submit करने के बाद उत्तरों में बदलाव नहीं कर सकेंगे।',
            icon: Icons.lock_outline_rounded,
          ),
          _instructionTile(
            tk: tk,
            number: '07',
            title: 'The test will be submitted automatically when time ends.',
            subtitle: 'समय समाप्त होने पर Test अपने आप Submit हो जाएगा।',
            icon: Icons.alarm_rounded,
          ),
          const SizedBox(height: 10),

          // Negative Marking को अलग और स्पष्ट रूप से दिखाएँ।
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: negativeMarking
                  ? tk.accentSoft
                  : tk.successSoft,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: negativeMarking
                    ? tk.accentSoft
                    : tk.successSoft,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  negativeMarking
                      ? Icons.warning_amber_rounded
                      : Icons.check_circle_outline_rounded,
                  color: negativeMarking
                      ? tk.warning
                      : tk.success,
                  size: 25,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        negativeMarking
                            ? 'Negative Marking लागू है'
                            : 'No Negative Marking',
                        style: TextStyle(
                          color: negativeMarking
                              ? tk.warning
                              : tk.success,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        negativeMarking
                            ? 'हर गलत उत्तर पर $negativeMarks अंक काटे जाएँगे।\n'
                                ' $negativeMarks marks will be deducted for each wrong answer.'
                            : 'गलत उत्तर के लिए कोई अंक नहीं काटे जाएँगे।\n'
                                'No marks will be deducted for wrong answers.',
                        style: TextStyle(
                          color: tk.textSecondary,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 17),

          // Test छोड़ने पर मौजूदा TestScreen का exit/cancel व्यवहार लागू रहेगा।
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: tk.primarySoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: navy,
                  size: 19,
                ),
                SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Start करने से पहले शांत जगह चुनें और Internet Connection जाँच लें। '
                    'Choose a quiet place and check your internet connection before starting.',
                    style: TextStyle(
                      color: tk.textSecondary,
                      fontSize: 11,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),

      // Start Button हमेशा स्क्रीन के नीचे उपलब्ध रहेगा।
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 11, 16, 12),
          decoration: BoxDecoration(
            color: tk.surface,
            border: Border(
              top: BorderSide(color: tk.border),
            ),
          ),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: () {
                // निर्देश पढ़ने के बाद मौजूदा Test Screen ही खोलें।
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TestScreen(
                      testId: testId,
                      testTitle: testTitle,
                      durationMinutes: durationMinutes,
                      totalMarks: totalMarks,
                    ),
                  ),
                );
              },
              icon: Icon(Icons.play_arrow_rounded, size: 23),
              label: Text(
                'Start Test / टेस्ट शुरू करें',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: orange,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Section Heading के लिए reusable छोटा Widget।
  Widget _sectionHeading(String title, String subtitle, {required TestKoshColors tk}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: tk.primary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: TextStyle(
            color: tk.textSecondary,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  // Test Overview का एक Metric Card।
  Widget _infoCard({
    required IconData icon,
    required String value,
    required String label,
    required String hindiLabel,
    required TestKoshColors tk,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 112),
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 5),
      decoration: BoxDecoration(
        color: tk.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: tk.border),
        boxShadow: [
          BoxShadow(
            color: tk.primary.withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: tk.primary, size: 23),
          const SizedBox(height: 7),
          Text(
            value,
            style: TextStyle(
              color: tk.primary,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tk.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            hindiLabel,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tk.textMuted,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }

  // Hindi + English में एक Test Instruction दिखाएँ।
  Widget _instructionTile({
    required String number,
    required String title,
    required String subtitle,
    required IconData icon,
    required TestKoshColors tk,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tk.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tk.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 36,
            width: 36,
            decoration: BoxDecoration(
              color: tk.primarySoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              icon,
              color: tk.primary,
              size: 19,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: tk.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: tk.textSecondary,
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            number,
            style: TextStyle(
              color: tk.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  // Database में मौजूद Test Type को पढ़ने योग्य Label में बदलें।
  String _testTypeLabel(String value) {
    switch (value.toLowerCase()) {
      case 'pyq':
        return 'PREVIOUS YEAR QUESTIONS / PYQ';
      case 'practice':
      case 'practice_test':
        return 'PRACTICE TEST';
      case 'topic_test':
        return 'TOPIC TEST';
      case 'mixed':
      case 'mixed_test':
        return 'MIXED TEST';
      case 'daily_quiz':
        return 'DAILY QUIZ';
      case 'current_affairs':
        return 'CURRENT AFFAIRS';
      case 'mock':
      case 'mock_test':
      case 'full_mock':
        return 'FULL MOCK TEST';
      default:
        return value.replaceAll('_', ' ').toUpperCase();
    }
  }
}