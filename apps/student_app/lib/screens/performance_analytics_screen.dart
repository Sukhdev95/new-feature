// TestKosh में इस्तेमाल होने वाली UI Library
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'testkosh_theme.dart';

// App की चुनी हुई Hindi/English भाषा के लिए
import '../services/language_service.dart';

class PerformanceAnalyticsScreen extends StatefulWidget {
  final bool showAppBar;

  const PerformanceAnalyticsScreen({super.key, this.showAppBar = true});

  @override
  State<PerformanceAnalyticsScreen> createState() =>
      _PerformanceAnalyticsScreenState();
}

class _PerformanceAnalyticsScreenState
    extends State<PerformanceAnalyticsScreen> {
  // Supabase से आने वाला वास्तविक Analytics Data
  List<Map<String, dynamic>> analyticsData = [];

  // पुराने और नए Tests की Performance History
  List<Map<String, dynamic>> trendData = [];

  bool isLoading = true;
  String? errorMessage;

  // Trend Data की अलग Loading और Error स्थिति
  bool isTrendLoading = true;
  String? trendErrorMessage;

  // लंबे Analytics पेज को छोटा और Interactive रखने के लिए UI State
  bool _showAllHistory = false;
  bool _showAllSubjects = false;
  bool _showAllTopics = false;
  bool _showAllActions = false;
  bool _showOnlyWeakTopics = false;

  // 0 = सभी Tests, अन्यथा चुने गए हाल के Tests
  int _trendRange = 5;

  Color get navy => context.tk.primary;
  Color get orange => context.tk.accent;

  @override
  void initState() {
    super.initState();

    // मौजूदा Analytics Data Load करें
    loadAnalytics();

    // पुराने Tests की Performance History Load करें
    loadPerformanceTrend();
  }

  // Logged-in Student का Analytics Data प्राप्त करें
  Future<void> loadAnalytics() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });



    try {
      final user = Supabase.instance.client.auth.currentUser;

      if (user == null) {
        throw Exception('Student Login नहीं है।');
      }

      final response = await Supabase.instance.client.rpc(
        'get_student_performance_analytics',
      );

      analyticsData = (response as List)
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (error) {
      debugPrint('ANALYTICS ERROR: $error');
      errorMessage = 'प्रदर्शन डेटा लोड नहीं हो सका। कृपया Internet जाँचकर पुनः प्रयास करें।';
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  // Login Student के सभी Submitted Tests की History प्राप्त करें
  Future<void> loadPerformanceTrend() async {
    if (mounted) {
      setState(() {
        isTrendLoading = true;
        trendErrorMessage = null;
      });
    }

    try {
      final user = Supabase.instance.client.auth.currentUser;

      if (user == null) {
        throw Exception('Student Login नहीं है।');
      }

      // Supabase Function से Performance History प्राप्त करें
      final response = await Supabase.instance.client.rpc(
        'get_student_performance_trend',
      );

      trendData = (response as List)
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      // Trend और History को पुराने से नए क्रम में रखें
      trendData.sort((a, b) {
        final dateA = DateTime.tryParse(a['submitted_at']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final dateB = DateTime.tryParse(b['submitted_at']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return dateA.compareTo(dateB);
      });

      debugPrint('TREND: Total Records = ${trendData.length}');
      debugPrint('TREND: Successfully Loaded');
    } catch (error, stackTrace) {
      trendErrorMessage = 'टेस्ट हिस्ट्री लोड नहीं हो सकी। कृपया पुनः प्रयास करें।';
      debugPrint('TREND ERROR: $error');
      debugPrint('$stackTrace');
    } finally {
      if (mounted) {
        setState(() => isTrendLoading = false);
      }
    }
  }

  // Refresh पर Analytics और Test History दोनों एक साथ अपडेट करें
  Future<void> refreshAllAnalytics() async {
    await Future.wait([
      loadAnalytics(),
      loadPerformanceTrend(),
    ]);
  }

  // Database के सभी Topics का कुल Performance निकालें
  int get totalQuestions => analyticsData.fold(
        0,
        (sum, item) =>
            sum + ((item['total_answer_records'] as num?)?.toInt() ?? 0),
      );

  int get totalCorrect => analyticsData.fold(
        0,
        (sum, item) => sum + ((item['correct_answers'] as num?)?.toInt() ?? 0),
      );

  int get totalWrong => analyticsData.fold(
        0,
        (sum, item) => sum + ((item['wrong_answers'] as num?)?.toInt() ?? 0),
      );

  int get totalUnanswered => analyticsData.fold(
        0,
        (sum, item) =>
            sum + ((item['unanswered_questions'] as num?)?.toInt() ?? 0),
      );

  int get totalAttempted => totalCorrect + totalWrong;

  double get overallAccuracy => totalAttempted == 0
      ? 0
      : (totalCorrect / totalAttempted) * 100;

  // Reusable KPI Card - साफ और Consistent Design
  Widget performanceCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.tk.border),
        boxShadow: [
          BoxShadow(
            color: navy.withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: navy,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: context.tk.textMuted,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }

  // Section Heading - Accent Line के साथ
  Widget sectionHeading(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 12),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 20,
            decoration: BoxDecoration(
              color: orange,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // प्रत्येक Topic का Performance Card
  Widget topicCard(Map<String, dynamic> item) {
    final correct = (item['correct_answers'] as num?)?.toInt() ?? 0;
    final wrong = (item['wrong_answers'] as num?)?.toInt() ?? 0;
    final unanswered =
        (item['unanswered_questions'] as num?)?.toInt() ?? 0;

    final attempted = correct + wrong;
    final accuracy = attempted == 0 ? null : correct / attempted;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.tk.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item['subject_name']?.toString() ?? 'Unknown Subject',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: navy,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            item['topic_name']?.toString() ?? 'Unknown Topic',
            style: TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _smallStat('सही', correct, context.tk.success),
              _smallStat('गलत', wrong, context.tk.error),
              _smallStat('बिना उत्तर', unanswered, context.tk.accent),
              _smallStat(
                'Accuracy',
                accuracy == null
                    ? '—'
                    : '${(accuracy * 100).toStringAsFixed(1)}%',
                navy,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: accuracy ?? 0,
              minHeight: 7,
              backgroundColor: context.tk.surfaceSoft,
              color: accuracy == null
                  ? context.tk.textMuted
                  : accuracy < 0.6
                      ? context.tk.error
                      : context.tk.success,
            ),
          ),
        ],
      ),
    );
  }

  // Subject-wise Performance दिखाने वाला Card
  Widget subjectPerformanceCard(Map<String, dynamic> item) {
    final subjectName = item['subject_name']?.toString() ?? 'Unknown Subject';

    final correct = (item['correct_answers'] as num?)?.toInt() ?? 0;
    final wrong = (item['wrong_answers'] as num?)?.toInt() ?? 0;
    final attempted = (item['attempted_questions'] as num?)?.toInt() ?? 0;

    final accuracy =
        (item['accuracy_percentage'] as num?)?.toDouble();

    final progress = accuracy == null ? 0.0 : accuracy / 100;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.tk.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Subject Name और Accuracy
          Row(
            children: [
              Expanded(
                child: Text(
                  subjectName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: navy,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                accuracy == null
                    ? 'No Attempts'
                    : '${accuracy.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: accuracy == null
                      ? context.tk.textMuted
                      : accuracy >= 60
                          ? context.tk.success
                          : context.tk.error,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Accuracy Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 9,
              backgroundColor: context.tk.surfaceSoft,
              color: accuracy == null
                  ? context.tk.textMuted
                  : accuracy >= 60
                      ? context.tk.success
                      : context.tk.accent,
            ),
          ),

          const SizedBox(height: 10),

          // सही, गलत और Attempted प्रश्न
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              Text(
                'Attempted: $attempted',
                style: TextStyle(fontSize: 12),
              ),
              Text(
                'Correct: $correct',
                style: TextStyle(
                  fontSize: 12,
                  color: context.tk.success,
                ),
              ),
              Text(
                'Wrong: $wrong',
                style: TextStyle(
                  fontSize: 12,
                  color: context.tk.error,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _smallStat(String label, dynamic value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value.toString(),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: context.tk.textMuted,
          ),
        ),
      ],
    );
  }

  // पर्याप्त Attempt वाले कम Accuracy Topics
  List<Map<String, dynamic>> get weakTopics {
    return analyticsData.where((item) {
      final correct = (item['correct_answers'] as num?)?.toInt() ?? 0;
      final wrong = (item['wrong_answers'] as num?)?.toInt() ?? 0;
      final attempted = correct + wrong;

      return attempted >= 3 && correct / attempted < 0.6;
    }).toList();
  }

  // Subject के अनुसार सभी Topic का Performance जोड़ें
  List<Map<String, dynamic>> get subjectPerformance {
    final Map<String, Map<String, dynamic>> grouped = {};

    for (final item in analyticsData) {
      final subjectName =
          item['subject_name']?.toString() ?? 'Unknown Subject';

      // Subject पहली बार मिलने पर उसका रिकॉर्ड बनाएँ
      final subject = grouped.putIfAbsent(
        subjectName,
        () => {
          'subject_name': subjectName,
          'total_answer_records': 0,
          'correct_answers': 0,
          'wrong_answers': 0,
          'unanswered_questions': 0,
        },
      );

      // उस Subject के सभी Topics का Data जोड़ें
      subject['total_answer_records'] =
          (subject['total_answer_records'] as int) +
          ((item['total_answer_records'] as num?)?.toInt() ?? 0);

      subject['correct_answers'] =
          (subject['correct_answers'] as int) +
          ((item['correct_answers'] as num?)?.toInt() ?? 0);

      subject['wrong_answers'] =
          (subject['wrong_answers'] as int) +
          ((item['wrong_answers'] as num?)?.toInt() ?? 0);

      subject['unanswered_questions'] =
          (subject['unanswered_questions'] as int) +
          ((item['unanswered_questions'] as num?)?.toInt() ?? 0);
    }

    // हर Subject की Accuracy निकालें
    final result = grouped.values.map((subject) {
      final correct = subject['correct_answers'] as int;
      final wrong = subject['wrong_answers'] as int;
      final attempted = correct + wrong;

      return {
        ...subject,
        'attempted_questions': attempted,
        'accuracy_percentage': attempted == 0
            ? null
            : (correct / attempted) * 100,
      };
    }).toList();

    // सबसे अधिक Accuracy वाला Subject ऊपर दिखेगा
    result.sort((a, b) {
      final accuracyA =
          (a['accuracy_percentage'] as num?)?.toDouble() ?? -1;
      final accuracyB =
          (b['accuracy_percentage'] as num?)?.toDouble() ?? -1;

      return accuracyB.compareTo(accuracyA);
    });

    return result;
  }

  // सबसे अच्छा Performance वाला Subject
  Map<String, dynamic>? get strongestSubject {
    final available = subjectPerformance
        .where((item) => (item['attempted_questions'] as int) > 0)
        .toList();

    return available.isEmpty ? null : available.first;
  }

  // सबसे कम Accuracy वाला Subject
  Map<String, dynamic>? get weakestSubject {
    final available = subjectPerformance
        .where((item) => (item['attempted_questions'] as int) > 0)
        .toList();

    return available.isEmpty ? null : available.last;
  }

  // Strongest और Weakest Subject का Insight Card
  Widget _learningInsightCard(
    String title,
    Map<String, dynamic> item,
    Color color,
    IconData icon,
  ) {
    final accuracy =
        (item['accuracy_percentage'] as num).toDouble();

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item['subject_name'].toString(),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: navy,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${accuracy.toStringAsFixed(1)}%',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // वास्तविक Performance के आधार पर सुधार के सुझाव तैयार करें
  List<Map<String, dynamic>> get recommendedActions {
    final List<Map<String, dynamic>> actions = [];

    for (final item in analyticsData) {
      final subject = item['subject_name']?.toString() ?? 'Unknown Subject';
      final topic = item['topic_name']?.toString() ?? 'Unknown Topic';

      final total =
          (item['total_answer_records'] as num?)?.toInt() ?? 0;
      final correct =
          (item['correct_answers'] as num?)?.toInt() ?? 0;
      final wrong =
          (item['wrong_answers'] as num?)?.toInt() ?? 0;
      final unanswered =
          (item['unanswered_questions'] as num?)?.toInt() ?? 0;

      final attempted = correct + wrong;

      // सभी प्रश्न Unanswered हैं तो पहले Practice शुरू करने का सुझाव
      if (attempted == 0 && total > 0) {
        actions.add({
          'title': 'Start Practicing',
          'description': 'इस Topic के प्रश्न अभी Attempt नहीं हुए हैं। पहले प्रश्न हल करें।',
          'subject': subject,
          'topic': topic,
          'icon': Icons.play_circle_outline,
          'color': context.tk.info,
        });
        continue;
      }

      // Accuracy 60% से कम होने पर Concept Revision का सुझाव
      if (attempted > 0 && (correct / attempted) < 0.60) {
        actions.add({
          'title': 'Revise Concepts',
          'description': 'इस Topic में Accuracy 60% से कम है। Concepts और Explanations दोबारा पढ़ें।',
          'subject': subject,
          'topic': topic,
          'icon': Icons.menu_book_outlined,
          'color': context.tk.accent,
        });
      }

      // कुल प्रश्नों में Unanswered का अनुपात अधिक होने पर
      // Time Management का सुझाव
      if (total > 0 && unanswered / total >= 0.30) {
        actions.add({
          'title': 'Improve Time Management',
          'description': 'काफी प्रश्न बिना उत्तर के हैं। समय का बेहतर प्रबंधन करके Test Practice करें।',
          'subject': subject,
          'topic': topic,
          'icon': Icons.timer_outlined,
          'color': context.tk.accent,
        });
      }

      // गलत उत्तर सही उत्तर से अधिक होने पर
      if (wrong > correct && attempted > 0) {
        actions.add({
          'title': 'Review Wrong Answers',
          'description': 'गलत उत्तरों को दोबारा देखें और सही उत्तरों के कारण समझें।',
          'subject': subject,
          'topic': topic,
          'icon': Icons.fact_check_outlined,
          'color': context.tk.error,
        });
      }
    }

    // स्क्रीन पर अधिकतम 5 उपयोगी सुझाव दिखाएँ
    return actions.take(5).toList();
  }

  // Recommended Action का UI Card
  Widget _recommendedActionCard(Map<String, dynamic> item) {
    final color = item['color'] as Color;
    final icon = item['icon'] as IconData;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: color.withValues(alpha: 0.30),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Suggestion Icon
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: color,
              size: 25,
            ),
          ),

          const SizedBox(width: 12),

          // Suggestion Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['title'].toString(),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: color,
                    fontSize: 14,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  item['subject'].toString(),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: navy,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  'Topic: ${item['topic']}',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.tk.textMuted,
                  ),
                ),

                const SizedBox(height: 7),

                Text(
                  item['description'].toString(),
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // किसी Test का Score Percentage निकालें
  double _scorePercentage(Map<String, dynamic> item) {
    final obtained = (item['obtained_marks'] as num?)?.toDouble() ?? 0;
    final total = (item['total_marks'] as num?)?.toDouble() ?? 0;
    if (total <= 0) return 0;
    return (obtained / total * 100).clamp(0.0, 100.0).toDouble();
  }

  // Test की Accuracy (Correct / Attempted) निकालें
  double? _accuracyPercentage(Map<String, dynamic> item) {
    final correct = (item['correct_answers'] as num?)?.toDouble() ?? 0;
    final wrong = (item['wrong_answers'] as num?)?.toDouble() ?? 0;
    final attempted = correct + wrong;
    if (attempted == 0) return null;
    return (correct / attempted * 100).clamp(0.0, 100.0).toDouble();
  }

  // तारीख और समय को पढ़ने योग्य रूप में दिखाएँ
  String _formatSubmittedAt(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return 'Date unavailable';

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day-$month-$year  $hour:$minute';
  }

  // Seconds को MM:SS में बदलें
  String _formatDuration(dynamic value) {
    final seconds = (value as num?)?.toInt() ?? 0;
    final minutesPart = (seconds ~/ 60).toString().padLeft(2, '0');
    final secondsPart = (seconds % 60).toString().padLeft(2, '0');
    return '$minutesPart:$secondsPart';
  }

  Map<String, dynamic>? get bestTest {
    if (trendData.isEmpty) return null;
    return trendData.reduce(
      (a, b) => _scorePercentage(a) >= _scorePercentage(b) ? a : b,
    );
  }

  Map<String, dynamic>? get lowestTest {
    if (trendData.isEmpty) return null;
    return trendData.reduce(
      (a, b) => _scorePercentage(a) <= _scorePercentage(b) ? a : b,
    );
  }

  // पहले और आखिरी Test के Score का अंतर
  double? get scoreImprovement {
    if (trendData.length < 2) return null;
    return _scorePercentage(trendData.last) -
        _scorePercentage(trendData.first);
  }

  // Performance Trend और Improvement Summary
  Widget performanceTrendCard() {
    if (isTrendLoading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (trendErrorMessage != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Performance Trend उपलब्ध नहीं है।',
                style: TextStyle(fontWeight: FontWeight.bold, color: navy),
              ),
              const SizedBox(height: 8),
              Text(trendErrorMessage!, maxLines: 3,
                  overflow: TextOverflow.ellipsis),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: loadPerformanceTrend,
                  child: const Text('Retry'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (trendData.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('अभी कोई Submitted Test History उपलब्ध नहीं है।'),
        ),
      );
    }

    // Chart में चुनी हुई अवधि के Tests दिखाएँ
    final visibleTrendData = _trendRange == 0
        ? trendData
        : trendData.length > _trendRange
            ? trendData.sublist(trendData.length - _trendRange)
            : trendData;
    final scores = visibleTrendData.map(_scorePercentage).toList();
    final accuracies = visibleTrendData.map(_accuracyPercentage).toList();
    final improvement = scoreImprovement ?? 0;
    final improvementText = improvement > 0
        ? '+${improvement.toStringAsFixed(1)}%'
        : '${improvement.toStringAsFixed(1)}%';
    final improvementColor = improvement > 0
        ? context.tk.success
        : improvement < 0
            ? context.tk.error
            : context.tk.textMuted;

    return Column(
      children: [
        Card(
          margin: const EdgeInsets.symmetric(vertical: 10),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Performance Trend',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: navy,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'आपके ${trendData.length} Submitted Tests का Progress',
                  style: TextStyle(color: context.tk.textMuted),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 18,
                  runSpacing: 8,
                  children: [
                    _TrendLegend(color: navy, label: 'Score'),
                    _TrendLegend(color: orange, label: 'Accuracy'),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Last 5'),
                        selected: _trendRange == 5,
                        onSelected: (_) => setState(() => _trendRange = 5),
                      ),
                      ChoiceChip(
                        label: const Text('Last 10'),
                        selected: _trendRange == 10,
                        onSelected: (_) => setState(() => _trendRange = 10),
                      ),
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _trendRange == 0,
                        onSelected: (_) => setState(() => _trendRange = 0),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 200,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _PerformanceTrendPainter(scores, accuracies, context.tk),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'पहला: ${scores.first.toStringAsFixed(1)}%',
                      style: TextStyle(fontSize: 12),
                    ),
                    Text(
                      'आखिरी: ${scores.last.toStringAsFixed(1)}%',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // Best, Lowest और Overall Improvement
        Row(
          children: [
            Expanded(
              child: _trendSummaryTile(
                'Best Score',
                '${_scorePercentage(bestTest!).toStringAsFixed(1)}%',
                Icons.emoji_events_outlined,
                context.tk.success,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _trendSummaryTile(
                'Lowest Score',
                '${_scorePercentage(lowestTest!).toStringAsFixed(1)}%',
                Icons.trending_down,
                context.tk.accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _trendSummaryTile(
          'Improvement (First to Latest)',
          trendData.length < 2 ? 'दो Tests आवश्यक हैं' : improvementText,
          Icons.insights_outlined,
          trendData.length < 2 ? context.tk.textMuted : improvementColor,
        ),
      ],
    );
  }

  // Trend Summary के लिए छोटा Card
  Widget _trendSummaryTile(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 3),
          Text(title, style: TextStyle(fontSize: 11)),
        ],
      ),
    );
  }

  // पुराने Submitted Tests की पूरी History
  // Test History को सीमित रखें; जरूरत पर पूरी History खोलें
  Widget testHistoryCard() {
    if (isTrendLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (trendData.isEmpty) {
      return _emptyAnalyticsCard('अभी Test History उपलब्ध नहीं है।');
    }

    final historyItems = trendData.reversed.toList();
    final visibleItems = _showAllHistory
        ? historyItems
        : historyItems.take(5).toList();

    return Column(
      children: [
        ...visibleItems.map((item) {
          final score = _scorePercentage(item);
          final accuracy = _accuracyPercentage(item);
          final title = item['test_title']?.toString() ?? 'Untitled Test';
          final correct = (item['correct_answers'] as num?)?.toInt() ?? 0;
          final wrong = (item['wrong_answers'] as num?)?.toInt() ?? 0;
          final unanswered =
              (item['unanswered_questions'] as num?)?.toInt() ?? 0;

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.tk.surface,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: context.tk.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: navy,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${score.toStringAsFixed(1)}%',
                      style: TextStyle(
                        color: score >= 60 ? context.tk.success : context.tk.accent,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _formatSubmittedAt(item['submitted_at']),
                  style: TextStyle(color: context.tk.textMuted, fontSize: 11),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: score / 100,
                    minHeight: 6,
                    backgroundColor: context.tk.border,
                    color: navy,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 7,
                  children: [
                    Text('Accuracy: ${accuracy == null ? '—' : '${accuracy.toStringAsFixed(1)}%'}'),
                    Text('Time: ${_formatDuration(item['time_taken_seconds'])}'),
                    Text('Correct: $correct',
                        style: TextStyle(color: context.tk.success, fontSize: 12)),
                    Text('Wrong: $wrong',
                        style: TextStyle(color: context.tk.error, fontSize: 12)),
                    Text('Skipped: $unanswered',
                        style: TextStyle(color: context.tk.accent, fontSize: 12)),
                  ],
                ),
              ],
            ),
          );
        }),
        if (historyItems.length > 5)
          _showMoreButton(
            expanded: _showAllHistory,
            onPressed: () => setState(() => _showAllHistory = !_showAllHistory),
            moreLabel: 'Show all ${historyItems.length} tests',
            lessLabel: 'Show less',
          ),
      ],
    );
  }

  // Analytics Screen का Professional UI
  @override
  Widget build(BuildContext context) {
    final language = LanguageService.of(context);

    return Scaffold(
      backgroundColor: this.context.tk.background,
      appBar: widget.showAppBar
          ? AppBar(
              elevation: 0,
              centerTitle: false,
              toolbarHeight: 68,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    language.text(
                        hi: 'आपकी Performance', en: 'Performance Analytics'),
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    language.text(
                        hi: 'तैयारी की विस्तृत रिपोर्ट',
                        en: 'Your preparation insights'),
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
              backgroundColor: navy,
              iconTheme: const IconThemeData(color: Colors.white),
              actions: [
                IconButton(
                  tooltip: language.text(hi: 'रिफ्रेश करें', en: 'Refresh'),
                  onPressed: refreshAllAnalytics,
                  icon: const Icon(Icons.refresh_rounded),
                ),
                const SizedBox(width: 4),
              ],
            )
          : null,
      body: isLoading
          ? Center(child: CircularProgressIndicator(color: orange))
          : errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: context.tk.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: this.context.tk.border),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.cloud_off_rounded,
                              color: this.context.tk.error, size: 44),
                          const SizedBox(height: 12),
                          Text(
                            'Analytics लोड नहीं हो पाया',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: navy,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            errorMessage!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: this.context.tk.textMuted,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 18),
                          ElevatedButton.icon(
                            onPressed: refreshAllAnalytics,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Retry'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: navy,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 22, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: refreshAllAnalytics,
                  color: orange,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
                    children: [
                      // Premium summary header
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [this.context.tk.primary, this.context.tk.primary],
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
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    language.text(hi: 'आपकी तैयारी, आपका प्रदर्शन', en: 'Your Preparation, Your Progress'),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    analyticsData.isEmpty
                                        ? language.text(hi: 'अभ्यास शुरू करें और अपनी प्रगति देखें', en: 'Start practicing to see your progress')
                                        : language.text(hi: 'अपने सही उत्तर और सुधार के अवसर देखें', en: 'Review your answers and areas to improve'),
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11,
                                      height: 1.35,
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      analyticsData.isEmpty
                                          ? language.text(hi: 'लर्निंग डैशबोर्ड', en: 'Learning Dashboard')
                                          : '$totalQuestions Questions Analysed',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 64,
                              height: 64,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  SizedBox.expand(
                                    child: CircularProgressIndicator(
                                      value: totalAttempted == 0
                                          ? 0
                                          : overallAccuracy / 100,
                                      strokeWidth: 7,
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.18),
                                      valueColor:
                                          AlwaysStoppedAnimation<Color>(
                                        this.context.tk.accent,
                                      ),
                                    ),
                                  ),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        totalAttempted == 0
                                            ? '—'
                                            : '${overallAccuracy.toStringAsFixed(0)}%',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 17,
                                        ),
                                      ),
                                      const Text(
                                        'Accuracy',
                                        style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 9),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (analyticsData.isEmpty) ...[
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: context.tk.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: this.context.tk.border),
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                  color: this.context.tk.primarySoft,
                                  borderRadius: BorderRadius.circular(17),
                                ),
                                child: Icon(Icons.insights_rounded,
                                    color: navy, size: 30),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                language.text(hi: 'अभी प्रदर्शन का डेटा उपलब्ध नहीं है', en: 'Performance data is not available yet'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: navy,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                language.text(hi: 'कुछ प्रश्न हल करने के बाद यहाँ Accuracy, विषय और टॉपिक के अनुसार रिपोर्ट दिखाई देगी।', en: 'After attempting questions, your accuracy and subject/topic reports will appear here.'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: this.context.tk.textMuted,
                                  fontSize: 12,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        sectionHeading(language.text(hi: 'प्रदर्शन में बदलाव', en: 'Performance Trend & Improvement')),
                        performanceTrendCard(),
                        sectionHeading(language.text(hi: 'टेस्ट इतिहास', en: 'Test History')),
                        testHistoryCard(),
                      ] else ...[
                        const SizedBox(height: 20),
                        sectionHeading(language.text(hi: 'कुल प्रदर्शन', en: 'Overall Performance')),
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          // KPI Cards में नीचे का Label कटने से बचाने के लिए थोड़ी अधिक Height रखें।
                          childAspectRatio: 1.25,
                          children: [
                            performanceCard('Total Questions', '$totalQuestions',
                                Icons.quiz_outlined, navy),
                            performanceCard(
                              'Accuracy',
                              totalAttempted == 0
                                  ? '—'
                                  : '${overallAccuracy.toStringAsFixed(1)}%',
                              Icons.track_changes_rounded,
                              orange,
                            ),
                            performanceCard('Correct Answers', '$totalCorrect',
                                Icons.check_circle_outline_rounded, this.context.tk.success),
                            performanceCard('Wrong Answers', '$totalWrong',
                                Icons.cancel_outlined, this.context.tk.error),
                          ],
                        ),
                        sectionHeading(language.text(hi: 'उत्तर विश्लेषण', en: 'Answer Analysis')),
                        Container(
                          padding: const EdgeInsets.all(17),
                          decoration: BoxDecoration(
                            color: context.tk.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: this.context.tk.border),
                          ),
                          child: Column(
                            children: [
                              _analysisRow('Attempted Questions', totalAttempted,
                                  this.context.tk.info),
                              const SizedBox(height: 5),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: LinearProgressIndicator(
                                  value: totalQuestions == 0
                                      ? 0
                                      : totalAttempted / totalQuestions,
                                  minHeight: 8,
                                  backgroundColor: this.context.tk.border,
                                  color: this.context.tk.info,
                                ),
                              ),
                              const SizedBox(height: 13),
                              _analysisRow('Unanswered Questions',
                                  totalUnanswered, orange),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: LinearProgressIndicator(
                                  value: totalQuestions == 0
                                      ? 0
                                      : totalUnanswered / totalQuestions,
                                  minHeight: 8,
                                  backgroundColor: this.context.tk.goldSoft,
                                  color: orange,
                                ),
                              ),
                            ],
                          ),
                        ),
                        sectionHeading(language.text(hi: 'विषय के अनुसार प्रदर्शन', en: 'Subject-wise Performance')),
                        if (subjectPerformance.isEmpty)
                          _emptyAnalyticsCard(
                              'Subject Performance Data उपलब्ध नहीं है।')
                        else ...[
                          ...(_showAllSubjects
                                  ? subjectPerformance
                                  : subjectPerformance.take(4))
                              .map(subjectPerformanceCard),
                          if (subjectPerformance.length > 4)
                            _showMoreButton(
                              expanded: _showAllSubjects,
                              onPressed: () => setState(
                                  () => _showAllSubjects = !_showAllSubjects),
                              moreLabel: 'View all ${subjectPerformance.length} subjects',
                              lessLabel: 'Show fewer subjects',
                            ),
                        ],
                        sectionHeading(language.text(hi: 'आपकी तैयारी की स्थिति', en: 'Your Learning Insights')),
                        if (strongestSubject == null)
                          _emptyAnalyticsCard(
                              'Insights देखने के लिए पहले कुछ Questions Attempt करें।')
                        else
                          Column(
                            children: [
                              _learningInsightCard(
                                'Strongest Subject',
                                strongestSubject!,
                                this.context.tk.success,
                                Icons.trending_up_rounded,
                              ),
                              const SizedBox(height: 10),
                              _learningInsightCard(
                                'Needs More Practice',
                                weakestSubject!,
                                orange,
                                Icons.trending_down_rounded,
                              ),
                            ],
                          ),
                        sectionHeading(language.text(hi: 'प्रदर्शन में बदलाव', en: 'Performance Trend & Improvement')),
                        performanceTrendCard(),
                        sectionHeading(language.text(hi: 'टेस्ट इतिहास', en: 'Test History')),
                        testHistoryCard(),
                        sectionHeading(language.text(hi: 'सुधार के सुझाव', en: 'Recommended Actions')),
                        if (recommendedActions.isEmpty)
                          _emptyAnalyticsCard(
                              'अभी कोई विशेष सुधार सुझाव उपलब्ध नहीं है। नियमित Practice जारी रखें।')
                        else ...[
                          ...(_showAllActions
                                  ? recommendedActions
                                  : recommendedActions.take(3))
                              .map(_recommendedActionCard),
                          if (recommendedActions.length > 3)
                            _showMoreButton(
                              expanded: _showAllActions,
                              onPressed: () => setState(
                                  () => _showAllActions = !_showAllActions),
                              moreLabel: 'View all suggestions',
                              lessLabel: 'Show fewer suggestions',
                            ),
                        ],
                        sectionHeading(language.text(hi: 'टॉपिक के अनुसार प्रदर्शन', en: 'Topic-wise Performance')),
                        if (analyticsData.isEmpty)
                          _emptyAnalyticsCard('अभी Topic Performance उपलब्ध नहीं है।')
                        else ...[
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Wrap(
                              spacing: 8,
                              children: [
                                ChoiceChip(
                                  label: const Text('All Topics'),
                                  selected: !_showOnlyWeakTopics,
                                  onSelected: (_) => setState(
                                      () => _showOnlyWeakTopics = false),
                                ),
                                ChoiceChip(
                                  label: const Text('Needs Practice'),
                                  selected: _showOnlyWeakTopics,
                                  onSelected: (_) => setState(
                                      () => _showOnlyWeakTopics = true),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Builder(
                            builder: (context) {
                              final topicItems = _showOnlyWeakTopics
                                  ? weakTopics
                                  : analyticsData;
                              if (topicItems.isEmpty) {
                                return _emptyAnalyticsCard(
                                  'अभी इस Filter के लिए कोई Topic उपलब्ध नहीं है। कम से कम 3 प्रश्न Attempt करने के बाद कम Accuracy वाले Topics यहाँ दिखेंगे।',
                                );
                              }
                              final visibleTopics = _showAllTopics
                                  ? topicItems
                                  : topicItems.take(5);
                              return Column(
                                children: [
                                  ...visibleTopics.map(topicCard),
                                  if (topicItems.length > 5)
                                    _showMoreButton(
                                      expanded: _showAllTopics,
                                      onPressed: () => setState(
                                          () => _showAllTopics = !_showAllTopics),
                                      moreLabel: 'View all ${topicItems.length} topics',
                                      lessLabel: 'Show fewer topics',
                                    ),
                                ],
                              );
                            },
                          ),
                        ],
                        sectionHeading(language.text(hi: 'टेस्ट इतिहास', en: 'Test History')),
                        testHistoryCard(),
                      ],
                      const SizedBox(height: 18),
                      Center(
                        child: Text(
                          'नीचे खींचकर रिपोर्ट Refresh करें  •  Pull to refresh',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: this.context.tk.textMuted, fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  // लंबे Lists के लिए Reusable Show More / Show Less Button
  Widget _showMoreButton({
    required bool expanded,
    required VoidCallback onPressed,
    required String moreLabel,
    required String lessLabel,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 10),
      child: TextButton.icon(
        onPressed: onPressed,
        icon: Icon(
          expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
          size: 20,
        ),
        label: Text(expanded ? lessLabel : moreLabel),
        style: TextButton.styleFrom(
          foregroundColor: navy,
          textStyle: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  // Empty State के लिए एक जैसा Professional Card
  Widget _emptyAnalyticsCard(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.tk.border),
      ),
      child: Text(
        message,
        style: TextStyle(
          color: context.tk.textMuted,
          fontSize: 13,
          height: 1.5,
        ),
      ),
    );
  }

  Widget _analysisRow(String title, int value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title),
          Text(
            '$value',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}


// Score और Accuracy दोनों की Lines Draw करने वाला Custom Painter
class _PerformanceTrendPainter extends CustomPainter {
  final List<double> scores;
  final List<double?> accuracies;
  final TestKoshColors colors;

  _PerformanceTrendPainter(this.scores, this.accuracies, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    if (scores.isEmpty) return;

    const leftPadding = 30.0;
    const bottomPadding = 20.0;
    const topPadding = 10.0;
    const rightPadding = 10.0;

    final chartWidth = size.width - leftPadding - rightPadding;
    final chartHeight = size.height - topPadding - bottomPadding;

    final gridPaint = Paint()
      ..color = colors.textMuted.withValues(alpha: 0.18)
      ..strokeWidth = 1;

    final scorePaint = Paint()
      ..color = colors.primary
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final accuracyPaint = Paint()
      ..color = colors.accent
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final scorePointPaint = Paint()
      ..color = colors.primary
      ..style = PaintingStyle.fill;

    final accuracyPointPaint = Paint()
      ..color = colors.accent
      ..style = PaintingStyle.fill;

    // 0%, 25%, 50%, 75%, 100% की Grid Lines
    for (int i = 0; i <= 4; i++) {
      final y = topPadding + chartHeight * i / 4;
      canvas.drawLine(
        Offset(leftPadding, y),
        Offset(size.width - rightPadding, y),
        gridPaint,
      );

      final label = TextPainter(
        text: TextSpan(
          text: '${100 - (i * 25)}',
          style: TextStyle(color: colors.textMuted, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      );
      label.layout();
      label.paint(canvas, Offset(0, y - 6));
    }

    // किसी एक Data Series को Chart पर Draw करें
    void drawSeries(
      List<double?> values,
      Paint linePaint,
      Paint pointPaint,
    ) {
      final points = <Offset?>[];

      for (int i = 0; i < values.length; i++) {
        final value = values[i];
        if (value == null) {
          points.add(null);
          continue;
        }

        final x = values.length == 1
            ? leftPadding + chartWidth / 2
            : leftPadding + chartWidth * i / (values.length - 1);
        final boundedValue = value.clamp(0.0, 100.0).toDouble();
        final y = topPadding + chartHeight * (1 - boundedValue / 100);
        points.add(Offset(x, y));
      }

      // Null Accuracy वाले Tests पर Line को जोड़ने के बजाय Break रखें
      Offset? previous;
      for (final point in points) {
        if (point == null) {
          previous = null;
          continue;
        }
        if (previous != null) {
          canvas.drawLine(previous, point, linePaint);
        }
        canvas.drawCircle(point, 3.5, pointPaint);
        previous = point;
      }
    }

    drawSeries(
      scores.map<double?>((value) => value).toList(),
      scorePaint,
      scorePointPaint,
    );
    drawSeries(accuracies, accuracyPaint, accuracyPointPaint);
  }

  @override
  bool shouldRepaint(covariant _PerformanceTrendPainter oldDelegate) {
    return oldDelegate.scores != scores ||
        oldDelegate.accuracies != accuracies;
  }
}

// Chart में Score और Accuracy की पहचान के लिए Legend
class _TrendLegend extends StatelessWidget {
  final Color color;
  final String label;

  const _TrendLegend({
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 3,
          color: color,
        ),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontSize: 12)),
      ],
    );
  }
}