import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:testkosh/screens/leaderboard_screen.dart';
import 'answer_review_screen.dart';
import 'performance_analytics_screen.dart';
import 'revision_screen.dart';
import 'test_instructions_screen.dart';
import 'testkosh_theme.dart';
import '../services/language_service.dart';

// Test Result Screen – परिणाम और प्रदर्शन का सारांश
class ResultScreen extends StatefulWidget {
  final String attemptId;
  final String testTitle;

  const ResultScreen({
    super.key,
    required this.attemptId,
    required this.testTitle,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  // Supabase se Result load karna
  late Future<Map<String, dynamic>> resultFuture;

  Color get navy => context.tk.primary;
  Color get orange => context.tk.accent;
  Color get pageBackground => context.tk.background;

  @override
  void initState() {
    super.initState();
    resultFuture = loadResult();
  }

  // केवल वर्तमान Logged-in Student का Submitted Result प्राप्त करें
  Future<Map<String, dynamic>> loadResult() async {
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;

    // Login नहीं है तो Result Access रोक दें
    if (user == null) {
      throw Exception('Please sign in again.');
    }

    // केवल अपने Attempt का Submitted Result प्राप्त करें
    final response = await supabase
        .from('test_attempts')
        .select(
          'test_id, total_questions, attempted_questions, correct_answers, '
          'wrong_answers, unanswered_questions, obtained_marks, '
          'total_marks, time_taken_seconds, status',
        )
        .eq('id', widget.attemptId)
        .eq('user_id', user.id)
        .eq('status', 'submitted')
        .single();

    final result = Map<String, dynamic>.from(response);

    // Result में Test Type और Re-attempt metadata लोड करें।
    try {
      final test = await supabase
          .from('tests')
          .select(
            'id, title, title_hi, title_en, description, duration_minutes, '
            'total_questions, total_marks, negative_marking, negative_marks, '
            'test_type, original_exam_name',
          )
          .eq('id', response['test_id'].toString())
          .maybeSingle();
      result['test_type'] = test?['test_type'];
      if (test != null) {
        result['test_meta'] = Map<String, dynamic>.from(test);
      }
    } catch (error) {
      // पुराने Database schema में कुछ optional columns न होने पर fallback करें।
      final message = error.toString().toLowerCase();
      if (!message.contains('test_type') &&
          !message.contains('title_hi') &&
          !message.contains('schema cache') &&
          !message.contains('column')) {
        rethrow;
      }
      result['test_type'] = null;
    }

    return result;
  }

  // Seconds ko readable format mein convert karna
  String formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final remaining = seconds % 60;
    return '${minutes}m ${remaining}s';
  }

  String _testTypeLabel(String value, LanguageService language) {
    switch (value.toLowerCase()) {
      case 'pyq':
        return language.text(hi: 'पिछले वर्षों के प्रश्न (PYQ)', en: 'PYQ');
      case 'practice':
      case 'practice_test':
        return language.text(hi: 'अभ्यास टेस्ट', en: 'PRACTICE TEST');
      case 'topic_test':
        return language.text(hi: 'टॉपिक टेस्ट', en: 'TOPIC TEST');
      case 'mixed':
      case 'mixed_test':
        return language.text(hi: 'मिश्रित टेस्ट', en: 'MIXED TEST');
      case 'daily_quiz':
        return language.text(hi: 'दैनिक क्विज़', en: 'DAILY QUIZ');
      case 'current_affairs':
        return language.text(hi: 'करंट अफेयर्स', en: 'CURRENT AFFAIRS');
      case 'mock':
      case 'mock_test':
      case 'full_mock':
        return language.text(hi: 'फुल मॉक टेस्ट', en: 'FULL MOCK TEST');
      default:
        return value.replaceAll('_', ' ').toUpperCase();
    }
  }

  Map<String, dynamic> _performanceVerdict(
    double scorePercentage,
    LanguageService language,
  ) {
    if (scorePercentage >= 80) {
      return {
        'label': language.text(hi: 'उत्कृष्ट प्रदर्शन', en: 'Excellent'),
        'color': context.tk.success,
        'icon': Icons.workspace_premium_rounded,
      };
    }
    if (scorePercentage >= 60) {
      return {
        'label': language.text(hi: 'अच्छा प्रदर्शन', en: 'Good Job'),
        'color': context.tk.primary,
        'icon': Icons.thumb_up_alt_rounded,
      };
    }
    if (scorePercentage >= 40) {
      return {
        'label': language.text(hi: 'और बेहतर करें', en: 'Keep Improving'),
        'color': context.tk.warning,
        'icon': Icons.trending_up_rounded,
      };
    }
    return {
      'label': language.text(hi: 'और अभ्यास करें', en: 'Needs Practice'),
      'color': context.tk.error,
      'icon': Icons.auto_fix_high_rounded,
    };
  }

  Future<void> _copyScoreSummary({
    required LanguageService language,
    required String displayTitle,
    required double obtainedMarks,
    required double totalMarks,
    required double scorePercentage,
    required double accuracy,
    required int correct,
    required int wrong,
    required int unanswered,
    required int timeTaken,
  }) async {
    final summaryText = language.isHindi
        ? [
            'TestKosh परिणाम सारांश',
            'टेस्ट: $displayTitle',
            'स्कोर: ${obtainedMarks.toStringAsFixed(2)} / ${totalMarks.toStringAsFixed(2)} (${scorePercentage.toStringAsFixed(1)}%)',
            'शुद्धता: ${accuracy.toStringAsFixed(1)}%',
            'सही: $correct | गलत: $wrong | छोड़े: $unanswered',
            'लगा समय: ${formatTime(timeTaken)}',
          ].join('\n')
        : [
            'TestKosh Result Scorecard',
            'Test: $displayTitle',
            'Score: ${obtainedMarks.toStringAsFixed(2)} / ${totalMarks.toStringAsFixed(2)} (${scorePercentage.toStringAsFixed(1)}%)',
            'Accuracy: ${accuracy.toStringAsFixed(1)}%',
            'Correct: $correct | Wrong: $wrong | Skipped: $unanswered',
            'Time Taken: ${formatTime(timeTaken)}',
          ].join('\n');

    final shareText = language.isHindi
        ? '$summaryText\n\nTestKosh App पर अपनी Rajasthan Exam तैयारी जाँचें!'
        : '$summaryText\n\nTest your Rajasthan Exam preparation on TestKosh App!';
    final verdict = _performanceVerdict(scorePercentage, language);
    final verdictColor = verdict['color'] as Color;
    final tk = context.tk;

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: tk.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: tk.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [navy, navy.withValues(alpha: 0.88)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: orange,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'TestKosh Scorecard',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            verdict['label'] as String,
                            style: TextStyle(
                              color: verdictColor == navy
                                  ? Colors.white
                                  : Colors.amberAccent,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      displayTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${obtainedMarks.toStringAsFixed(2)} / ${totalMarks.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '(${scorePercentage.toStringAsFixed(1)}%)',
                            style: TextStyle(
                              color: orange,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        Text(
                          '${language.text(hi: 'शुद्धता', en: 'Accuracy')}: ${accuracy.toStringAsFixed(1)}%',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        Text(
                          '✓ $correct  ✗ $wrong  – $unanswered',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        Text(
                          '⏱ ${formatTime(timeTaken)}',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () async {
                        final uri = Uri.parse(
                          'https://wa.me/?text=${Uri.encodeComponent(shareText)}',
                        );
                        Navigator.pop(sheetCtx);
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      },
                      icon: const Icon(Icons.chat_rounded, size: 18),
                      label: const Text('WhatsApp'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF229ED9),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () async {
                        final uri = Uri.parse(
                          'https://t.me/share/url?url=${Uri.encodeComponent('https://testkosh.in')}&text=${Uri.encodeComponent(shareText)}',
                        );
                        Navigator.pop(sheetCtx);
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      },
                      icon: const Icon(Icons.send_rounded, size: 18),
                      label: const Text('Telegram'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: shareText));
                    if (!sheetCtx.mounted) return;
                    Navigator.pop(sheetCtx);
                    if (!mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(
                            language.text(
                              hi: 'परिणाम सारांश कॉपी हो गया।',
                              en: 'Result summary copied!',
                            ),
                          ),
                        ),
                      );
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: Text(
                    language.text(hi: 'सारांश कॉपी करें', en: 'Copy Summary'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _reattemptTest(
    Map<String, dynamic> testMeta,
    String displayTitle,
    LanguageService language,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TestInstructionsScreen(
          testId: testMeta['id'].toString(),
          testTitle: displayTitle,
          testTitleEnglish: testMeta['title_en']?.toString() ?? '',
          examName: (testMeta['original_exam_name']?.toString().trim().isNotEmpty == true)
              ? testMeta['original_exam_name'].toString()
              : language.text(hi: 'टेस्टकोश परीक्षा', en: 'TestKosh Exam'),
          description: testMeta['description']?.toString() ?? '',
          durationMinutes: (testMeta['duration_minutes'] as num?)?.toInt() ?? 0,
          totalQuestions: (testMeta['total_questions'] as num?)?.toInt() ?? 0,
          totalMarks: (testMeta['total_marks'] as num?)?.toInt() ?? 0,
          negativeMarking: testMeta['negative_marking'] == true,
          negativeMarks: (testMeta['negative_marks'] as num?)?.toDouble() ?? 0.0,
          testType: testMeta['test_type']?.toString() ?? '',
        ),
      ),
    );
  }

  // छोटे Statistics Card – एक Row में दो Cards
  Widget resultCard(
    String title,
    String value,
    Color color,
    IconData icon,
  ) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.all(5),
        padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 10),
        decoration: BoxDecoration(
          color: context.tk.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.18)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 25),
            const SizedBox(height: 9),
            Text(
              value,
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: context.tk.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // अतिरिक्त जानकारी को साफ़-सुथरी Row में दिखाना
  Widget resultRow(String title, String value, {bool last = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: context.tk.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                value,
                style: TextStyle(
                  color: context.tk.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          if (!last) ...[
            const SizedBox(height: 11),
            Divider(height: 1, color: context.tk.surfaceSoft),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final language = LanguageService.of(context);

    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        backgroundColor: tk.header,
        foregroundColor: tk.onHeader,
        elevation: 0,
        title: Text(
          language.text(hi: 'टेस्ट परिणाम', en: 'Test Result'),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        automaticallyImplyLeading: false,
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: resultFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: CircularProgressIndicator(color: navy),
            );
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.cloud_off_rounded,
                      color: tk.textMuted,
                      size: 52,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      language.text(
                        hi: 'परिणाम लोड नहीं हो सका।',
                        en: 'Could not load test result.',
                      ),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      language.text(
                        hi: 'कृपया इंटरनेट कनेक्शन जाँचकर दोबारा प्रयास करें।',
                        en: 'Please check your internet connection and try again.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: tk.textSecondary),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      onPressed: () {
                        setState(() {
                          resultFuture = loadResult();
                        });
                      },
                      icon: const Icon(Icons.refresh),
                      label: Text(
                        language.text(hi: 'पुनः प्रयास करें', en: 'Retry'),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: navy,
                        foregroundColor: tk.onPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final result = snapshot.data!;
          final testMeta = result['test_meta'] is Map
              ? Map<String, dynamic>.from(result['test_meta'] as Map)
              : null;

          final displayTitle =
              testMeta?['title_hi']?.toString().trim().isNotEmpty == true
                  ? testMeta!['title_hi'].toString()
                  : widget.testTitle;

          // Supabase से आए मौजूदा Result fields ही उपयोग किए जा रहे हैं।
          final totalQuestions =
              (result['total_questions'] as num).toInt();
          final attempted =
              (result['attempted_questions'] as num).toInt();
          final correct = (result['correct_answers'] as num).toInt();
          final wrong = (result['wrong_answers'] as num).toInt();
          final unanswered =
              (result['unanswered_questions'] as num).toInt();
          final obtainedMarks =
              (result['obtained_marks'] as num).toDouble();
          final totalMarks = (result['total_marks'] as num).toDouble();
          final timeTaken =
              (result['time_taken_seconds'] as num).toInt();

          // Accuracy attempted questions पर और Score Percentage total marks पर आधारित है।
          final accuracy =
              attempted == 0 ? 0.0 : (correct / attempted) * 100;
          final scorePercentage =
              totalMarks <= 0 ? 0.0 : (obtainedMarks / totalMarks) * 100;
          final scoreProgress =
              (scorePercentage / 100).clamp(0.0, 1.0).toDouble();
          final statusText = result['status']?.toString().toLowerCase() == 'submitted'
              ? language.text(hi: 'सबमिट हो गया', en: 'Submitted')
              : result['status'].toString();

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Test complete header
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: Theme.of(context).brightness == Brightness.dark
                          ? [tk.surfaceSoft, tk.surface]
                          : [navy, tk.primary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: navy.withValues(alpha: 0.14),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        height: 46,
                        width: 46,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.emoji_events_rounded,
                          color: orange,
                          size: 26,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        language.text(
                          hi: 'टेस्ट पूरा हुआ!',
                          en: 'Test Completed!',
                        ),
                        style: TextStyle(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? tk.textPrimary
                              : Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        language.text(
                          hi: 'टेस्ट पूरा करने के लिए बधाई',
                          en: 'Congratulations on completing the test',
                        ),
                        style: TextStyle(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? tk.textSecondary
                              : Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        displayTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? tk.textPrimary
                              : Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (result['test_type'] != null &&
                          result['test_type'].toString().trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context).brightness == Brightness.dark
                                ? tk.surfaceSoft
                                : Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _testTypeLabel(
                              result['test_type'].toString(),
                              language,
                            ),
                            style: TextStyle(
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? tk.textPrimary
                                  : Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Main Score Card
                Builder(
                  builder: (cardContext) {
                    final verdict = _performanceVerdict(scorePercentage, language);
                    final verdictColor = verdict['color'] as Color;
                    return Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: cardContext.tk.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: tk.border),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: verdictColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      verdict['icon'] as IconData,
                                      size: 15,
                                      color: verdictColor,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      verdict['label'] as String,
                                      style: TextStyle(
                                        color: verdictColor,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: language.text(
                                  hi: 'परिणाम सारांश कॉपी करें',
                                  en: 'Copy Result Summary',
                                ),
                                onPressed: () => _copyScoreSummary(
                                  language: language,
                                  displayTitle: displayTitle,
                                  obtainedMarks: obtainedMarks,
                                  totalMarks: totalMarks,
                                  scorePercentage: scorePercentage,
                                  accuracy: accuracy,
                                  correct: correct,
                                  wrong: wrong,
                                  unanswered: unanswered,
                                  timeTaken: timeTaken,
                                ),
                                icon: Icon(
                                  Icons.share_rounded,
                                  size: 20,
                                  color: navy,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            language.text(hi: 'आपका स्कोर', en: 'Your Score'),
                            style: TextStyle(
                              color: tk.textSecondary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${obtainedMarks.toStringAsFixed(2)} / ${totalMarks.toStringAsFixed(2)}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: navy,
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${scorePercentage.toStringAsFixed(1)}% ${language.text(hi: 'अंक', en: 'Score')}',
                            style: TextStyle(
                              color: orange,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: LinearProgressIndicator(
                              value: scoreProgress,
                              minHeight: 9,
                              backgroundColor: tk.border,
                              valueColor: AlwaysStoppedAnimation<Color>(orange),
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Direct Test Leaderboard Button
                          SizedBox(
                            height: 50,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => LeaderboardScreen(
                                      initialTestId: result['test_id']?.toString(),
                                    ),
                                  ),
                                );
                              },
                              icon: Icon(
                                Icons.emoji_events_rounded,
                                color: navy,
                                size: 20,
                              ),
                              label: Text(
                                language.text(
                                  hi: 'इस टेस्ट का लीडरबोर्ड देखें',
                                  en: 'View Test Leaderboard',
                                ),
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: navy,
                                side: BorderSide(color: navy.withValues(alpha: 0.55)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),

                const SizedBox(height: 20),

                Text(
                  language.text(hi: 'उत्तर विश्लेषण', en: 'Answer Analysis'),
                  style: TextStyle(
                    color: navy,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 9),

                if (totalQuestions > 0) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      height: 11,
                      child: Row(
                        children: [
                          if (correct > 0)
                            Expanded(
                              flex: correct,
                              child: Container(color: tk.success),
                            ),
                          if (wrong > 0)
                            Expanded(
                              flex: wrong,
                              child: Container(color: tk.error),
                            ),
                          if (unanswered > 0)
                            Expanded(
                              flex: unanswered,
                              child: Container(color: tk.warning),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                // Answer Statistics
                Row(
                  children: [
                    resultCard(
                      language.text(hi: 'सही', en: 'Correct'),
                      '$correct',
                      tk.success,
                      Icons.check_circle_rounded,
                    ),
                    resultCard(
                      language.text(hi: 'गलत', en: 'Wrong'),
                      '$wrong',
                      tk.error,
                      Icons.cancel_rounded,
                    ),
                  ],
                ),
                Row(
                  children: [
                    resultCard(
                      language.text(hi: 'छोड़े गए', en: 'Skipped'),
                      '$unanswered',
                      tk.warning,
                      Icons.help_outline_rounded,
                    ),
                    resultCard(
                      language.text(hi: 'हल किए', en: 'Attempted'),
                      '$attempted',
                      navy,
                      Icons.edit_note_rounded,
                    ),
                  ],
                ),

                const SizedBox(height: 15),

                // Test Details
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: tk.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: tk.border),
                  ),
                  child: Column(
                    children: [
                      resultRow(
                        language.text(hi: 'कुल प्रश्न', en: 'Total Questions'),
                        '$totalQuestions',
                      ),
                      resultRow(
                        language.text(hi: 'लगा समय', en: 'Time Taken'),
                        formatTime(timeTaken),
                      ),
                      resultRow(
                        language.text(
                          hi: 'औसत समय / प्रश्न',
                          en: 'Avg Time / Question',
                        ),
                        totalQuestions > 0
                            ? '${(timeTaken / totalQuestions).toStringAsFixed(1)}s'
                            : '—',
                      ),
                      resultRow(
                        language.text(hi: 'सबमिशन स्थिति', en: 'Submission Status'),
                        statusText,
                        last: true,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // Answer Review Button – existing navigation preserved
                SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => AnswerReviewScreen(
                            attemptId: widget.attemptId,
                            testTitle: displayTitle,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.fact_check_rounded),
                    label: Text(
                      language.text(hi: 'उत्तर देखें', en: 'Review Answers'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: navy,
                      side: BorderSide(color: navy, width: 1.3),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),

                if (testMeta != null) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          _reattemptTest(testMeta, displayTitle, language),
                      icon: const Icon(Icons.replay_rounded, size: 20),
                      label: Text(
                        language.text(
                          hi: 'यह टेस्ट फिर से दें',
                          en: 'Re-attempt Test',
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: orange,
                        side: BorderSide(color: orange.withValues(alpha: 0.65)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 10),

                // Quick Revision & Analytics shortcuts
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const RevisionScreen(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                        label: Text(
                          language.text(hi: 'रिवीजन', en: 'Revise'),
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: orange,
                          side: BorderSide(
                            color: orange.withValues(alpha: 0.5),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PerformanceAnalyticsScreen(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.insights_rounded, size: 18),
                        label: Text(
                          language.text(hi: 'विश्लेषण', en: 'Analytics'),
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: navy,
                          side: BorderSide(color: tk.border),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 11),

                // Home Button – existing navigation preserved
                SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).popUntil(
                        (route) => route.isFirst,
                      );
                    },
                    icon: const Icon(Icons.home_rounded),
                    label: Text(
                      language.text(hi: 'होम पर जाएँ', en: 'Back to Home'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: navy,
                      foregroundColor: tk.onPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}