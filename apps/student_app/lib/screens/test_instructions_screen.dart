import 'package:material_ui/material_ui.dart';
import 'testkosh_theme.dart';

import 'test_screen.dart';
import '../services/language_service.dart';

// टेस्ट शुरू होने से पहले विद्यार्थी को सभी जरूरी जानकारी दिखाएँ।
class TestInstructionsScreen extends StatefulWidget {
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
  State<TestInstructionsScreen> createState() => _TestInstructionsScreenState();
}

class _TestInstructionsScreenState extends State<TestInstructionsScreen> {
  // निर्देशों की डिफ़ॉल्ट भाषा हिन्दी रहेगी; ऊपर Translate आइकन से हिन्दी/अंग्रेज़ी बदल सकते हैं।
  bool _isInstructionsHindi = true;

  String _pickText(
    LanguageService language, {
    required String hi,
    required String en,
  }) {
    return _isInstructionsHindi ? hi : en;
  }

  String _formatMarkValue(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final language = LanguageService.of(context);
    final navy = tk.primary;
    final blue = tk.primary;
    final orange = tk.accent;
    final background = tk.background;

    final double perQuestionMarks = widget.totalQuestions > 0
        ? widget.totalMarks / widget.totalQuestions
        : 0.0;
    final String positiveLabel = '+${_formatMarkValue(perQuestionMarks)}';
    final String negativeLabel =
        widget.negativeMarking && widget.negativeMarks > 0
            ? '-${_formatMarkValue(widget.negativeMarks)}'
            : '0';

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        title: Text(
          _pickText(
            language,
            hi: 'टेस्ट निर्देश',
            en: 'Test Instructions',
          ),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        backgroundColor: tk.surface,
        foregroundColor: navy,
        elevation: 0,
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: _isInstructionsHindi
                ? 'View instructions in English'
                : 'निर्देश हिन्दी में देखें',
            icon: const Icon(Icons.translate_rounded),
            onPressed: () {
              setState(() => _isInstructionsHindi = !_isInstructionsHindi);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
        children: [
          // Test का मुख्य परिचय।
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [navy, blue],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: navy.withValues(alpha: 0.14),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      height: 36,
                      width: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.assignment_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.examName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  widget.testTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    height: 1.25,
                  ),
                ),
                if (widget.testTitleEnglish.trim().isNotEmpty &&
                    widget.testTitleEnglish != widget.testTitle) ...[
                  const SizedBox(height: 3),
                  Text(
                    widget.testTitleEnglish,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (widget.testType.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Text(
                      _testTypeLabel(widget.testType, language),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
                if (widget.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 13),
                  Text(
                    widget.description,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ],
                if (widget.originalExamLabels.isNotEmpty) ...[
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
                            '${_pickText(language, hi: 'मूल परीक्षा', en: 'Original Exam')}: '
                            '${widget.originalExamLabels.join(', ')}',
                            style: const TextStyle(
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
            _pickText(
              language,
              hi: 'टेस्ट की मुख्य जानकारी',
              en: 'Test Overview',
            ),
            _pickText(
              language,
              hi: 'प्रश्न, समय और अंक योजना की जाँच करें',
              en: 'Review questions, duration, and marking scheme',
            ),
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
                  value: '${widget.totalQuestions}',
                  label: _pickText(language, hi: 'प्रश्न', en: 'Questions'),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _infoCard(
                  tk: tk,
                  icon: Icons.timer_outlined,
                  value: '${widget.durationMinutes}',
                  label: _pickText(language, hi: 'मिनट', en: 'Minutes'),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _infoCard(
                  tk: tk,
                  icon: Icons.stars_rounded,
                  value: '${widget.totalMarks}',
                  label: _pickText(language, hi: 'कुल अंक', en: 'Total Marks'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // प्रति-प्रश्न अंक योजना (Per-Question Marking Breakdown)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: tk.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: tk.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _markingChip(
                    value: positiveLabel,
                    label: _pickText(
                      language,
                      hi: 'सही उत्तर',
                      en: 'Correct',
                    ),
                    bg: tk.successSoft,
                    fg: tk.success,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _markingChip(
                    value: negativeLabel,
                    label: _pickText(language, hi: 'गलत उत्तर', en: 'Wrong'),
                    bg: widget.negativeMarking && widget.negativeMarks > 0
                        ? tk.accentSoft
                        : tk.primarySoft,
                    fg: widget.negativeMarking && widget.negativeMarks > 0
                        ? tk.warning
                        : tk.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _markingChip(
                    value: '0',
                    label: _pickText(
                      language,
                      hi: 'छोड़ा गया',
                      en: 'Unanswered',
                    ),
                    bg: tk.background,
                    fg: tk.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          _sectionHeading(
            _pickText(
              language,
              hi: 'महत्वपूर्ण निर्देश',
              en: 'Important Instructions',
            ),
            _pickText(
              language,
              hi: 'टेस्ट शुरू करने से पहले नियम ध्यान से पढ़ें',
              en: 'Read all instructions carefully before starting',
            ),
            tk: tk,
          ),
          const SizedBox(height: 12),

          _instructionTile(
            tk: tk,
            number: '01',
            title: _pickText(
              language,
              hi: 'टेस्ट शुरू होते ही टाइमर चालू हो जाएगा।',
              en: 'Timer starts immediately when the test opens.',
            ),
            icon: Icons.timer_rounded,
          ),
          _instructionTile(
            tk: tk,
            number: '02',
            title: _pickText(
              language,
              hi: 'उत्तर चुनने से पहले प्रत्येक प्रश्न ध्यान से पढ़ें।',
              en: 'Read each question carefully before selecting an answer.',
            ),
            icon: Icons.menu_book_rounded,
          ),
          _instructionTile(
            tk: tk,
            number: '03',
            title: _pickText(
              language,
              hi: 'प्रश्न बदलने के लिए Previous और Next बटन का उपयोग करें।',
              en: 'Use Previous and Next buttons to navigate between questions.',
            ),
            icon: Icons.swap_horiz_rounded,
          ),
          _instructionTile(
            tk: tk,
            number: '04',
            title: _pickText(
              language,
              hi: 'बाद में देखने के लिए किसी भी प्रश्न को Review में Mark कर सकते हैं।',
              en: 'You can mark any question for review and revisit it later.',
            ),
            icon: Icons.bookmark_add_outlined,
          ),
          _instructionTile(
            tk: tk,
            number: '05',
            title: _pickText(
              language,
              hi: 'टेस्ट सबमिट करने से पहले अपने सभी उत्तर जाँच लें।',
              en: 'Review your selected answers before submitting the test.',
            ),
            icon: Icons.fact_check_outlined,
          ),
          _instructionTile(
            tk: tk,
            number: '06',
            title: _pickText(
              language,
              hi: 'सबमिट करने के बाद उत्तरों में बदलाव नहीं किया जा सकेगा।',
              en: 'Once submitted, answers cannot be modified.',
            ),
            icon: Icons.lock_outline_rounded,
          ),
          _instructionTile(
            tk: tk,
            number: '07',
            title: _pickText(
              language,
              hi: 'समय समाप्त होने पर टेस्ट अपने आप सबमिट हो जाएगा।',
              en: 'The test will be submitted automatically when time runs out.',
            ),
            icon: Icons.alarm_rounded,
          ),
          const SizedBox(height: 10),

          // Negative Marking को अलग और स्पष्ट रूप से दिखाएँ।
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: widget.negativeMarking ? tk.accentSoft : tk.successSoft,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: widget.negativeMarking
                    ? tk.warning.withValues(alpha: 0.25)
                    : tk.success.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  widget.negativeMarking
                      ? Icons.warning_amber_rounded
                      : Icons.check_circle_outline_rounded,
                  color: widget.negativeMarking ? tk.warning : tk.success,
                  size: 25,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.negativeMarking
                            ? _pickText(
                                language,
                                hi: 'नेगेटिव मार्किंग लागू है',
                                en: 'Negative Marking Applicable',
                              )
                            : _pickText(
                                language,
                                hi: 'कोई नेगेटिव मार्किंग नहीं',
                                en: 'No Negative Marking',
                              ),
                        style: TextStyle(
                          color: widget.negativeMarking ? tk.warning : tk.success,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        widget.negativeMarking
                            ? _pickText(
                                language,
                                hi: 'हर सही उत्तर पर $positiveLabel अंक मिलेंगे और हर गलत उत्तर पर ${_formatMarkValue(widget.negativeMarks)} अंक काटे जाएँगे।',
                                en: 'Each correct answer awards $positiveLabel marks and ${_formatMarkValue(widget.negativeMarks)} marks will be deducted for each wrong answer.',
                              )
                            : _pickText(
                                language,
                                hi: 'हर सही उत्तर पर $positiveLabel अंक मिलेंगे। गलत उत्तर के लिए कोई अंक नहीं काटे जाएँगे।',
                                en: 'Each correct answer awards $positiveLabel marks. No marks will be deducted for wrong answers.',
                              ),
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
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    _pickText(
                      language,
                      hi: 'शुरू करने से पहले शांत जगह चुनें और अपना इंटरनेट कनेक्शन जाँच लें।',
                      en: 'Choose a quiet place and check your internet connection before starting.',
                    ),
                    style: TextStyle(
                      color: tk.textSecondary,
                      fontSize: 11.5,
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
                      testId: widget.testId,
                      testTitle: widget.testTitle,
                      durationMinutes: widget.durationMinutes,
                      totalMarks: widget.totalMarks,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.play_arrow_rounded, size: 23),
              label: Text(
                _pickText(
                  language,
                  hi: 'टेस्ट शुरू करें',
                  en: 'Start Test',
                ),
                style: const TextStyle(
                  fontSize: 15.5,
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

  Widget _markingChip({
    required String value,
    required String label,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: fg,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fg.withValues(alpha: 0.85),
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // Section Heading के लिए reusable छोटा Widget।
  Widget _sectionHeading(
    String title,
    String subtitle, {
    required TestKoshColors tk,
  }) {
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
    required TestKoshColors tk,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 102),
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
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tk.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // चुनी हुई भाषा में एक Test Instruction दिखाएँ।
  Widget _instructionTile({
    required String number,
    required String title,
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
        crossAxisAlignment: CrossAxisAlignment.center,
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
            child: Text(
              title,
              style: TextStyle(
                color: tk.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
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
  String _testTypeLabel(String value, LanguageService language) {
    switch (value.toLowerCase()) {
      case 'pyq':
        return _pickText(
          language,
          hi: 'पिछले वर्षों के प्रश्न (PYQ)',
          en: 'PREVIOUS YEAR QUESTIONS (PYQ)',
        );
      case 'practice':
      case 'practice_test':
        return _pickText(language, hi: 'अभ्यास टेस्ट', en: 'PRACTICE TEST');
      case 'topic_test':
        return _pickText(language, hi: 'टॉपिक टेस्ट', en: 'TOPIC TEST');
      case 'mixed':
      case 'mixed_test':
        return _pickText(language, hi: 'मिश्रित टेस्ट', en: 'MIXED TEST');
      case 'daily_quiz':
        return _pickText(language, hi: 'दैनिक क्विज़', en: 'DAILY QUIZ');
      case 'current_affairs':
        return _pickText(language, hi: 'करंट अफेयर्स', en: 'CURRENT AFFAIRS');
      case 'mock':
      case 'mock_test':
      case 'full_mock':
        return _pickText(language, hi: 'फुल मॉक टेस्ट', en: 'FULL MOCK TEST');
      default:
        return value.replaceAll('_', ' ').toUpperCase();
    }
  }
}