import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'answer_review_screen.dart';
import 'performance_analytics_screen.dart';
import 'revision_screen.dart';
import 'testkosh_theme.dart';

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
      throw Exception('कृपया दोबारा Login करें।');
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

    // Result में Test Type दिखाएँ; Migration से पहले Unclassified रहेगा।
    try {
      final test = await supabase
          .from('tests')
          .select('test_type')
          .eq('id', response['test_id'].toString())
          .maybeSingle();
      result['test_type'] = test?['test_type'];
    } catch (error) {
      // पुराने Database में test_type Column न होने पर Result फिर भी खुलेगा।
      final message = error.toString().toLowerCase();
      if (!message.contains('test_type') &&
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

  Map<String, dynamic> _performanceVerdict(double scorePercentage) {
    if (scorePercentage >= 80) {
      return {
        'label': 'Excellent / उत्कृष्ट प्रदर्शन',
        'color': context.tk.success,
        'icon': Icons.workspace_premium_rounded,
      };
    }
    if (scorePercentage >= 60) {
      return {
        'label': 'Good Job / अच्छा प्रदर्शन',
        'color': context.tk.primary,
        'icon': Icons.thumb_up_alt_rounded,
      };
    }
    if (scorePercentage >= 40) {
      return {
        'label': 'Keep Improving / और बेहतर करें',
        'color': context.tk.warning,
        'icon': Icons.trending_up_rounded,
      };
    }
    return {
      'label': 'Needs Practice / और अभ्यास करें',
      'color': context.tk.error,
      'icon': Icons.auto_fix_high_rounded,
    };
  }

  Future<void> _copyScoreSummary({
    required double obtainedMarks,
    required double totalMarks,
    required double scorePercentage,
    required double accuracy,
    required int correct,
    required int wrong,
    required int unanswered,
    required int timeTaken,
  }) async {
    final summaryText = [
      'TestKosh Result Scorecard',
      'Test: ${widget.testTitle}',
      'Score: ${obtainedMarks.toStringAsFixed(2)} / ${totalMarks.toStringAsFixed(2)} (${scorePercentage.toStringAsFixed(1)}%)',
      'Accuracy: ${accuracy.toStringAsFixed(1)}%',
      'Correct: $correct | Wrong: $wrong | Skipped: $unanswered',
      'Time Taken: ${formatTime(timeTaken)}',
    ].join('\n');

    await Clipboard.setData(ClipboardData(text: summaryText));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Result summary copied! / परिणाम सारांश कॉपी हो गया।',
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
    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'Test Result / टेस्ट परिणाम',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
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
                      color: this.context.tk.textMuted,
                      size: 52,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Result load नहीं हो सका।',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'कृपया Internet Connection जाँचकर दोबारा प्रयास करें।',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: this.context.tk.textSecondary),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      onPressed: () {
                        setState(() {
                          resultFuture = loadResult();
                        });
                      },
                      icon: Icon(Icons.refresh),
                      label: Text('Retry / पुनः प्रयास'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: navy,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final result = snapshot.data!;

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

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Test complete header
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [navy, this.context.tk.primary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: navy.withValues(alpha: 0.16),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        height: 58,
                        width: 58,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.emoji_events_rounded,
                          color: orange,
                          size: 34,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Test Completed!',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'टेस्ट पूरा करने के लिए बधाई',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.testTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (result['test_type'] != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            result['test_type'].toString().toUpperCase(),
                            style: TextStyle(
                              color: Colors.white,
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
                    final verdict = _performanceVerdict(scorePercentage);
                    final verdictColor = verdict['color'] as Color;
                    return Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: cardContext.tk.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: this.context.tk.border),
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
                                tooltip: 'Copy Result Summary',
                                onPressed: () => _copyScoreSummary(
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
                            'आपका स्कोर / Your Score',
                            style: TextStyle(
                              color: this.context.tk.textSecondary,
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
                            '${scorePercentage.toStringAsFixed(1)}% Score',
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
                              backgroundColor: this.context.tk.border,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(orange),
                            ),
                          ),
                          const SizedBox(height: 13),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Accuracy / शुद्धता',
                                style: TextStyle(
                                  color: this.context.tk.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                '${accuracy.toStringAsFixed(1)}%',
                                style: TextStyle(
                                  color: navy,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),

                const SizedBox(height: 20),

                Text(
                  'Answer Analysis / उत्तर विश्लेषण',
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
                              child: Container(color: this.context.tk.success),
                            ),
                          if (wrong > 0)
                            Expanded(
                              flex: wrong,
                              child: Container(color: this.context.tk.error),
                            ),
                          if (unanswered > 0)
                            Expanded(
                              flex: unanswered,
                              child: Container(color: this.context.tk.warning),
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
                      'Correct / सही',
                      '$correct',
                      this.context.tk.success,
                      Icons.check_circle_rounded,
                    ),
                    resultCard(
                      'Wrong / गलत',
                      '$wrong',
                      this.context.tk.error,
                      Icons.cancel_rounded,
                    ),
                  ],
                ),
                Row(
                  children: [
                    resultCard(
                      'Skipped / छोड़े',
                      '$unanswered',
                      this.context.tk.warning,
                      Icons.help_outline_rounded,
                    ),
                    resultCard(
                      'Attempted / किए',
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
                    color: context.tk.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: this.context.tk.border),
                  ),
                  child: Column(
                    children: [
                      resultRow('Total Questions / कुल प्रश्न', '$totalQuestions'),
                      resultRow('Time Taken / लगा समय', formatTime(timeTaken)),
                      resultRow(
                        'Avg Time / Question',
                        totalQuestions > 0
                            ? '${(timeTaken / totalQuestions).toStringAsFixed(1)}s'
                            : '—',
                      ),
                      resultRow(
                        'Submission Status / स्थिति',
                        result['status'].toString(),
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
                            testTitle: widget.testTitle,
                          ),
                        ),
                      );
                    },
                    icon: Icon(Icons.fact_check_rounded),
                    label: Text(
                      'Review Answers / उत्तर देखें',
                      style: TextStyle(fontWeight: FontWeight.w700),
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
                        label: const Text(
                          'Revise / रिवीजन',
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
                        label: const Text(
                          'Analytics / ग्राफ',
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: navy,
                          side: BorderSide(
                            color: this.context.tk.border,
                          ),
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
                    icon: Icon(Icons.home_rounded),
                    label: Text(
                      'Back to Home / होम पर जाएँ',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: navy,
                      foregroundColor: Colors.white,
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