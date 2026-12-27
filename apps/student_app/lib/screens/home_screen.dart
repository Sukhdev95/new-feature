import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'testkosh_theme.dart';

import '../services/language_service.dart';
import '../services/notification_service.dart';
import '../widgets/testkosh_logo.dart';
import '../widgets/ask_help_sheet.dart';
import 'exam_detail_screen.dart';
import 'my_results_screen.dart';
import 'my_tests_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'leaderboard_screen.dart';
// Student Performance और Topic-wise Analytics Screen
import 'performance_analytics_screen.dart';
import 'result_screen.dart';
import 'revision_screen.dart';
import 'saved_questions_screen.dart';
import 'daily_quiz_screen.dart';
import 'current_affairs_screen.dart';
import 'test_category_screen.dart';

// TestKosh का मुख्य Home और Student Dashboard
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Bottom Navigation का चुना हुआ Tab
  int selectedIndex = 0;
  // Exit confirmation dialog एक साथ बार-बार खुलने से रोकें।
  bool _isExitDialogOpen = false;
  int _unreadNotificationsCount = 0;
  int _tipOffset = 0;
  final NotificationService _notificationService = NotificationService();

  // Student Dashboard का Data Load करें
  late Future<Map<String, dynamic>> dashboardFuture;

  @override
  void initState() {
    super.initState();

    // केवल Student Dashboard का Data Load करें
    dashboardFuture = loadDashboard();
    _loadUnreadNotifications();
  }

  Future<void> _loadUnreadNotifications() async {
    try {
      final list = await _notificationService.getNotifications();
      final unread = list.where((item) => item['is_read'] != true).length;
      if (mounted) {
        setState(() => _unreadNotificationsCount = unread);
      }
    } catch (_) {
      // Unread badge optional है; error पर silent रहें।
    }
  }

  // Logged-in Student का वास्तविक Dashboard Data प्राप्त करें
  Future<Map<String, dynamic>> loadDashboard() async {
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw Exception('कृपया दोबारा Login करें।');
    }

    // Profile अलग से लोड करें; Profile की समस्या से पूरा Dashboard बंद न हो।
    Map<String, dynamic>? profile;
    try {
      profile = await supabase
          .from('profiles')
          .select('full_name, mobile_number')
          .eq('id', user.id)
          .maybeSingle();
    } catch (_) {
      profile = null;
    }

    // Dashboard के लिए केवल Submitted Attempts का जरूरी Data लें।
    final attemptRows = await supabase
        .from('test_attempts')
        .select(
          'id, test_id, started_at, submitted_at, created_at, status, '
          'total_questions, attempted_questions, correct_answers, '
          'wrong_answers, obtained_marks, total_marks',
        )
        .eq('user_id', user.id)
        .eq('status', 'submitted')
        .order('created_at', ascending: false);

    final attempts = (attemptRows as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();

    // Attempt में आए Test IDs निकालें ताकि उनके Exam की जानकारी मिल सके
    final testIds = attempts
        .map((item) => item['test_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();

    final Map<String, Map<String, dynamic>> testMap = {};

    if (testIds.isNotEmpty) {
      // Test/Exam का नाम अतिरिक्त जानकारी है; इसके न मिलने पर Dashboard फिर भी खुले।
      try {
                final testRows = await supabase
            .from('tests')
            .select('id, title, title_hi, title_en, original_exam_name, original_exam_year')
            .inFilter('id', testIds);

        final testList = (testRows as List<dynamic>)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();

        for (final test in testList) {
          testMap[test['id'] as String] = test;
        }
      } catch (_) {
        // Test metadata optional है; Attempts से Performance फिर भी दिखेगी।
      }
    }

    // कुल Performance की गणना
    int totalQuestions = 0;
    int attemptedQuestions = 0;
    int correctAnswers = 0;
    int wrongAnswers = 0;
    double totalObtainedMarks = 0;
    double totalMaximumMarks = 0;
    double percentageSum = 0;
    int percentageAttempts = 0;

    final Map<String, Map<String, dynamic>> examStats = {};
    final Map<DateTime, Map<String, int>> dailyActivity = {};

    for (final attempt in attempts) {
      final totalQ = _toInt(attempt['total_questions']);
      final attemptedQ = _toInt(attempt['attempted_questions']);
      final correct = _toInt(attempt['correct_answers']);
      final wrong = _toInt(attempt['wrong_answers']);
      final obtained = _toDouble(attempt['obtained_marks']);
      final maximum = _toDouble(attempt['total_marks']);

      totalQuestions += totalQ;
      attemptedQuestions += attemptedQ;
      correctAnswers += correct;
      wrongAnswers += wrong;
      totalObtainedMarks += obtained;
      totalMaximumMarks += maximum;

      // हर Test की Percentage निकालें; Negative Percentage भी सुरक्षित रखें
      if (maximum > 0) {
        percentageSum += (obtained / maximum) * 100;
        percentageAttempts++;
      }

      // PYQ में सेव Exam Name/Year के आधार पर वास्तविक Exam-wise Progress बनाएँ।
      final testId = attempt['test_id'] as String?;
      final test = testId == null ? null : testMap[testId];
      final examName = (test?['original_exam_name'] ?? '').toString().trim();
      final examYear = (test?['original_exam_year'] ?? '').toString().trim();
      final examKey = examName.isEmpty ? null : '$examName|$examYear';
      final examLabel = examYear.isEmpty ? examName : '$examName ($examYear)';

      if (examKey != null) {
        final stats = examStats.putIfAbsent(examKey, () {
          return {
            'name': examLabel,
            'attempts': 0,
            'questions': 0,
            'attempted': 0,
            'correct': 0,
            'wrong': 0,
            'percentage_sum': 0.0,
            'percentage_count': 0,
          };
        });

        stats['attempts'] = (stats['attempts'] as int) + 1;
        stats['questions'] = (stats['questions'] as int) + totalQ;
        stats['attempted'] = (stats['attempted'] as int) + attemptedQ;
        stats['correct'] = (stats['correct'] as int) + correct;
        stats['wrong'] = (stats['wrong'] as int) + wrong;

        if (maximum > 0) {
          stats['percentage_sum'] =
              (stats['percentage_sum'] as double) + (obtained / maximum * 100);
          stats['percentage_count'] = (stats['percentage_count'] as int) + 1;
        }
      }

      // Activity Date को Mobile की Local Date में बदलें
      final dateValue = attempt['started_at'] ?? attempt['created_at'];
      if (dateValue != null) {
        final localDate = DateTime.parse(dateValue.toString()).toLocal();
        final day = DateTime(localDate.year, localDate.month, localDate.day);
        final activity = dailyActivity.putIfAbsent(day, () {
          return {'tests': 0, 'questions': 0, 'correct': 0};
        });
        activity['tests'] = activity['tests']! + 1;
        activity['questions'] = activity['questions']! + attemptedQ;
        activity['correct'] = activity['correct']! + correct;
      }
    }

    // Exam-wise Percentage तैयार करें
    final examProgress =
        examStats.values.map((stats) {
          final count = stats['percentage_count'] as int;
          final average = count == 0
              ? 0.0
              : (stats['percentage_sum'] as double) / count;

          return {...stats, 'average_percentage': average};
        }).toList()..sort(
          (a, b) => (b['attempts'] as int).compareTo(a['attempts'] as int),
        );

    // पिछले सात दिनों की Activity और Study Streak निकालें
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final lastSevenDays = List.generate(
      7,
      (index) => todayDate.subtract(Duration(days: 6 - index)),
    );

    final activeDates = dailyActivity.keys.toSet();
    int currentStreak = 0;
    int longestStreak = 0;
    int runningStreak = 0;

    // आज Activity न होने पर भी कल तक की लगातार Streak को Current मानें
    var streakDate = activeDates.contains(todayDate)
        ? todayDate
        : todayDate.subtract(const Duration(days: 1));

    while (activeDates.contains(streakDate)) {
      currentStreak++;
      streakDate = streakDate.subtract(const Duration(days: 1));
    }

    final sortedDates = activeDates.toList()..sort();
    DateTime? previousDate;
    for (final date in sortedDates) {
      if (previousDate != null && date.difference(previousDate).inDays == 1) {
        runningStreak++;
      } else {
        runningStreak = 1;
      }
      if (runningStreak > longestStreak) {
        longestStreak = runningStreak;
      }
      previousDate = date;
    }

    final recentAttempts = attempts.take(5).map((attempt) {
      final testId = attempt['test_id'] as String?;
      final test = testId == null ? null : testMap[testId];
      return {
        ...attempt,
        'test_title': test?['title'] ?? test?['title_hi'] ?? test?['title_en'] ?? 'Test',
        'test_title_hi': test?['title_hi'] ?? test?['title'] ?? test?['title_en'] ?? 'Test',
        'test_title_en': test?['title_en'] ?? test?['title'] ?? test?['title_hi'] ?? 'Test',
      };
    }).toList();

    final todayActivity = dailyActivity[todayDate];

    return {
      'student_name': profile?['full_name'] ?? '',
      'mobile_number': profile?['mobile_number'] ?? '',
      'total_tests': attempts.length,
      'total_questions': totalQuestions,
      'attempted_questions': attemptedQuestions,
      'correct_answers': correctAnswers,
      'wrong_answers': wrongAnswers,
      'accuracy': attemptedQuestions == 0
          ? 0.0
          : (correctAnswers / attemptedQuestions) * 100,
      'average_percentage': percentageAttempts == 0
          ? 0.0
          : percentageSum / percentageAttempts,
      'obtained_marks': totalObtainedMarks,
      'maximum_marks': totalMaximumMarks,
      'exam_progress': examProgress,
      'recent_attempts': recentAttempts,
      'daily_activity': dailyActivity,
      'last_seven_days': lastSevenDays,
      'active_days': activeDates.length,
      'current_streak': currentStreak,
      'longest_streak': longestStreak,
      'today_tests': todayActivity?['tests'] ?? 0,
      'today_questions': todayActivity?['questions'] ?? 0,
    };
  }

  int _toInt(dynamic value) => (value as num?)?.toInt() ?? 0;

  double _toDouble(dynamic value) => (value as num?)?.toDouble() ?? 0.0;

  // Dashboard को दोबारा Load करने की सुविधा
  Future<void> _refreshDashboard() async {
    setState(() {
      dashboardFuture = loadDashboard();
    });
    _loadUnreadNotifications();
    await dashboardFuture;
  }

  // Android Back दबाने पर पहले Home Tab पर लौटें; Home पर हों तो Exit पूछें।
  void _handleAppBack() {
    if (selectedIndex != 0) {
      setState(() => selectedIndex = 0);
      return;
    }
    _showExitConfirmation();
  }

  // App से बाहर निकलने से पहले विद्यार्थी से पुष्टि लें।
  Future<void> _showExitConfirmation() async {
    if (_isExitDialogOpen || !mounted) return;
    _isExitDialogOpen = true;

    final language = LanguageService.of(context);
    final shouldExit = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        title: Text(language.text(hi: 'ऐप बंद करें?', en: 'Exit TestKosh?')),
        content: Text(language.text(
          hi: 'क्या आप TestKosh ऐप से बाहर निकलना चाहते हैं?',
          en: 'Do you want to exit the TestKosh app?',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(language.text(hi: 'नहीं', en: 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(language.text(hi: 'हाँ, बाहर निकलें', en: 'Exit')),
          ),
        ],
      ),
    );

    _isExitDialogOpen = false;
    if (shouldExit == true && mounted) {
      // Android पर ऐप बंद करें; Logout नहीं होगा।
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = LanguageService.of(context);

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleAppBack();
      },
      child: Scaffold(
      appBar: AppBar(
        title: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            // Logo दबाने पर किसी भी Bottom Tab से Home पर लौटें।
            if (selectedIndex != 0) setState(() => selectedIndex = 0);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header में केवल logo emblem रखें, ताकि brand name साथ में आए।
                const TestKoshLogo(
                  size: 38,
                  showText: false,
                ),
                const SizedBox(width: 7),
                Transform.translate(
                  // Logo ke visible center ke saath wordmark ko visually align karein.
                  offset: const Offset(0, 3),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'Test',
                          style: TextStyle(
                            color: context.tk.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        TextSpan(
                          text: 'Kosh',
                          style: TextStyle(
                            color: context.tk.accent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    style: const TextStyle(
                      fontSize: 21,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          // एक Tap से Hindi और English भाषा बदलें।
          IconButton(
            onPressed: () {
              language.setLanguage(language.isHindi ? 'en' : 'hi');
            },
            icon: const Icon(Icons.translate_rounded),
            tooltip: language.text(
              hi: 'Switch to English',
              en: 'हिंदी में बदलें',
            ),
          ),
          // Notifications Screen खोलें और वापस आने पर Unread Badge Refresh करें
          IconButton(
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              );
              _loadUnreadNotifications();
            },
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_none_rounded),
                if (_unreadNotificationsCount > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 17,
                        minHeight: 17,
                      ),
                      decoration: BoxDecoration(
                        color: context.tk.error,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: context.tk.surface,
                          width: 1.5,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          _unreadNotificationsCount > 99
                              ? '99+'
                              : '$_unreadNotificationsCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            tooltip: language.text(hi: 'सूचनाएँ', en: 'Notifications'),
          ),
          IconButton(
            onPressed: () => showAskHelpSheet(context),
            tooltip: language.text(hi: 'मदद / पूछें', en: 'Ask / Help'),
            icon: const Icon(Icons.help_outline_rounded),
          ),
          
          // Profile को ऊपर दाईं ओर से अलग Screen के रूप में खोलें
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ProfileScreen(),
                ),
              );
            },
            tooltip: language.text(hi: 'प्रोफाइल', en: 'Profile'),
            icon: Icon(Icons.account_circle_outlined),
          ),
          const SizedBox(width: 5),
        ],
      ),
      body: IndexedStack(
        index: selectedIndex,
        children: [
          homeContent(),
          const SubjectCatalogScreen(),
          const MyTestsScreen(),
          const MyResultsScreen(showAppBar: false),
          const LeaderboardScreen(showAppBar: false),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          setState(() => selectedIndex = index);
        },
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: language.text(hi: 'होम', en: 'Home'),
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: language.text(hi: 'विषय', en: 'Subjects'),
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment_rounded),
            label: language.text(hi: 'मेरे टेस्ट', en: 'My Tests'),
          ),
          NavigationDestination(
            icon: Icon(Icons.analytics_outlined),
            selectedIcon: Icon(Icons.analytics_rounded),
            label: language.text(hi: 'परिणाम', en: 'Results'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.emoji_events_outlined),
            selectedIcon: const Icon(Icons.emoji_events_rounded),
            label: language.text(hi: 'रैंकिंग', en: 'Ranks'),
          ),
        ],
      ),
      ),
    );
  }

  // Home Tab का पूरा Dashboard Content
  Widget homeContent() {
    final language = LanguageService.of(context);

    return FutureBuilder<Map<String, dynamic>>(
      future: dashboardFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return _dashboardError(language);
        }

        final data = snapshot.data ?? {};
        return RefreshIndicator(
          onRefresh: _refreshDashboard,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _welcomeCard(data, language),
                const SizedBox(height: 16),
                // Quick Access को Welcome Card के तुरंत बाद रखें।
                _quickStartCard(language),
                const SizedBox(height: 14),
                _continueLearningCard(language),
                const SizedBox(height: 10),
                _dailyStudyGoalCard(data, language),
                const SizedBox(height: 10),
                _weakSubjectsCard(language),
                const SizedBox(height: 22),
                _sectionTitle(
                  language.text(hi: 'आपकी Performance', en: 'Your Performance'),
                ),
                const SizedBox(height: 10),
                _performanceGrid(data, language),
                const SizedBox(height: 12),

              // Detailed Analytics Screen खोलने का Button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PerformanceAnalyticsScreen(),
                      ),
                    );
                  },
                  icon: Icon(
                    Icons.insights_rounded,
                    color: this.context.tk.primary,
                  ),
                  label: Text(
                    language.text(
                      hi: 'विस्तृत Performance देखें',
                      en: 'View Detailed Performance',
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: this.context.tk.primary,
                    side: BorderSide(
                    color: this.context.tk.primary,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),

                const SizedBox(height: 22),
                _studyStreakCard(data, language),
                const SizedBox(height: 18),
                _examProgressSection(data, language),
                const SizedBox(height: 22),
                _sectionTitle(
                  language.text(hi: 'हाल के परिणाम', en: 'Recent Results'),
                ),
                const SizedBox(height: 10),
                _recentResults(data, language),
                const SizedBox(height: 18),
                _studyTip(language),
              ],
            ),
          ),
        );
      },
    );
  }

  // PYQ, MCQ Practice, Current Affairs और Daily Quiz के Quick Access Cards।
  // Active Attempt resume अभी उपलब्ध नहीं है; यह Card Test Catalogue खोलता है।
  Widget _continueLearningCard(dynamic language) {
    return _homeActionCard(
      icon: Icons.menu_book_rounded,
      title: language.text(hi: 'पढ़ाई जारी रखें', en: 'Continue Learning'),
      subtitle: language.text(
        hi: 'अपने उपलब्ध टेस्ट और अभ्यास देखें।',
        en: 'Explore your available tests and practice.',
      ),
      actionLabel: language.text(hi: 'टेस्ट देखें', en: 'View Tests'),
      onTap: () => setState(() => selectedIndex = 2),
    );
  }

  // आज Submit हुए Tests में हल किए गए प्रश्नों के आधार पर दैनिक लक्ष्य।
  Widget _dailyStudyGoalCard(Map<String, dynamic> data, dynamic language) {
    const dailyGoal = 30;
    final completed = _toInt(data['today_questions']);
    final progress = (completed / dailyGoal).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.tk.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.flag_rounded, color: context.tk.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  language.text(hi: 'आज का अध्ययन लक्ष्य', en: "Today's Study Goal"),
                  style: TextStyle(
                    color: context.tk.primary,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                '$completed / $dailyGoal',
                style: TextStyle(
                  color: context.tk.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: context.tk.border,
              color: context.tk.accent,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            completed >= dailyGoal
                ? language.text(hi: 'आज का लक्ष्य पूरा हुआ!', en: "Today's goal completed!")
                : language.text(
                    hi: 'आज Submit किए गए टेस्ट में हल किए प्रश्न। लक्ष्य: 30 प्रश्न प्रतिदिन।',
                    en: 'Questions attempted in tests submitted today. Daily target: 30 questions.',
                  ),
            style: TextStyle(color: context.tk.textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _weakSubjectsCard(dynamic language) {
    return _homeActionCard(
      icon: Icons.trending_down_rounded,
      title: language.text(hi: 'कमज़ोर विषय', en: 'Weak Subjects'),
      subtitle: language.text(
        hi: 'कम Accuracy वाले विषय पहचानें और अभ्यास करें।',
        en: 'Find subjects that need more practice.',
      ),
      actionLabel: language.text(hi: 'रिपोर्ट देखें', en: 'View Report'),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const PerformanceAnalyticsScreen(),
          ),
        );
      },
    );
  }

  Widget _homeActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onTap,
  }) {
    return Material(
      color: context.tk.surface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: context.tk.border),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: context.tk.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: context.tk.primary),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: context.tk.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: context.tk.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                actionLabel,
                style: TextStyle(
                  color: context.tk.accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.tk.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickStartCard(dynamic language) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.tk.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            language.text(hi: 'त्वरित अभ्यास', en: 'Quick Access'),
            style: TextStyle(
              color: context.tk.primary,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            language.text(
              hi: 'अपनी तैयारी के अनुसार अभ्यास का प्रकार चुनें।',
              en: 'Choose a practice category to continue.',
            ),
            style: TextStyle(color: context.tk.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 2.45,
            children: [
              _quickAccessTile(
                icon: Icons.history_edu_rounded,
                title: language.text(hi: 'PYQ', en: 'PYQ'),
                subtitle: language.text(hi: 'पिछले वर्षों के प्रश्न', en: 'Previous Year Questions'),
                onTap: () => _openTestCategory(
                  testType: 'pyq',
                  titleHindi: 'पिछले वर्षों के प्रश्न',
                  titleEnglish: 'Previous Year Questions',
                  descriptionHindi: 'पिछली परीक्षाओं के प्रश्नों का अभ्यास करें।',
                  descriptionEnglish: 'Practice questions from previous exams.',
                  icon: Icons.history_edu_rounded,
                ),
              ),
              _quickAccessTile(
                icon: Icons.fact_check_rounded,
                title: language.text(hi: 'MCQ Practice', en: 'MCQ Practice'),
                subtitle: language.text(hi: 'विषयवार अभ्यास', en: 'Topic-wise Practice'),
                onTap: () => _openTestCategory(
                  testType: 'practice_test',
                  titleHindi: 'MCQ अभ्यास',
                  titleEnglish: 'MCQ Practice',
                  descriptionHindi: 'विभिन्न विषयों के MCQ टेस्ट हल करें।',
                  descriptionEnglish: 'Solve MCQ tests across subjects.',
                  icon: Icons.fact_check_rounded,
                ),
              ),
              _quickAccessTile(
                icon: Icons.newspaper_rounded,
                title: language.text(hi: 'करेंट अफेयर्स', en: 'Current Affairs'),
                subtitle: language.text(hi: 'समसामयिक घटनाएँ', en: 'Latest Topics'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const CurrentAffairsScreen(),
                  ),
                ),
              ),
              _quickAccessTile(
                icon: Icons.today_rounded,
                title: language.text(hi: 'डेली क्विज', en: 'Daily Quiz'),
                subtitle: language.text(hi: 'रोज़ाना टेस्ट', en: 'Daily Test'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const DailyQuizScreen(),
                  ),
                ),
              ),
              _quickAccessTile(
                icon: Icons.auto_fix_high_rounded,
                title: language.text(hi: 'रिवीजन हब', en: 'Revision Hub'),
                subtitle: language.text(hi: 'गलत व छूटे प्रश्न', en: 'Wrong & Skipped'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const RevisionScreen(),
                  ),
                ),
              ),
              _quickAccessTile(
                icon: Icons.bookmarks_rounded,
                title: language.text(hi: 'सेव प्रश्न', en: 'Saved Questions'),
                subtitle: language.text(hi: 'बुकमार्क संग्रह', en: 'Bookmarked Qs'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const SavedQuestionsScreen(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Category screen खोलने के लिए एक साझा navigation method।
  void _openTestCategory({
    required String testType,
    required String titleHindi,
    required String titleEnglish,
    required String descriptionHindi,
    required String descriptionEnglish,
    required IconData icon,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TestCategoryScreen(
          testType: testType,
          titleHindi: titleHindi,
          titleEnglish: titleEnglish,
          descriptionHindi: descriptionHindi,
          descriptionEnglish: descriptionEnglish,
          icon: icon,
        ),
      ),
    );
  }

  Widget _quickAccessTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: context.tk.background,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              Icon(icon, color: context.tk.primary, size: 23),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.tk.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.tk.textSecondary,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  color: context.tk.accent, size: 17),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dashboardError(dynamic language) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 48, color: context.tk.textMuted),
            const SizedBox(height: 12),
            Text(
              language.text(
                hi: 'Dashboard का Data लोड नहीं हो सका।',
                en: 'Could not load dashboard data.',
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
            onPressed: _refreshDashboard,
              icon: Icon(Icons.refresh),
              label: Text(language.text(hi: 'Retry करें', en: 'Retry')),
            ),
          ],
        ),
      ),
    );
  }

  // Student का नाम और तैयारी का Welcome Card
  Widget _welcomeCard(Map<String, dynamic> data, dynamic language) {
    final name = (data['student_name'] as String? ?? '').trim();
    final displayName = name.isEmpty
        ? language.text(hi: 'विद्यार्थी', en: 'Student')
        : name;
    final streak = _toInt(data['current_streak']);
    final todayTests = _toInt(data['today_tests']);
    final todayQuestions = _toInt(data['today_questions']);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            context.tk.header,
            context.tk.header,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            language.text(
              hi: 'नमस्कार, $displayName!',
              en: 'Welcome, $displayName!',
            ),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            language.text(
              hi: 'आज की तैयारी, कल की सफलता।',
              en: 'Prepare today, succeed tomorrow.',
            ),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_fire_department_rounded,
                      size: 16,
                      color: context.tk.accent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      language.text(
                        hi: 'Streak: $streak दिन',
                        en: 'Streak: $streak d',
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.today_rounded,
                      size: 15,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      language.text(
                        hi: 'आज: $todayTests टेस्ट • $todayQuestions प्रश्न',
                        en: 'Today: $todayTests tests • $todayQuestions Qs',
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: () => setState(() => selectedIndex = 1),
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.tk.accent,
                  foregroundColor: Colors.white,
                ),
                label: Text(
                  language.text(hi: 'अभ्यास शुरू करें', en: 'Start Practicing'),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RevisionScreen()),
                  );
                  _refreshDashboard();
                },
                icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                ),
                label: Text(
                  language.text(hi: 'रिवीजन करें', en: 'Revision'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: context.tk.primary,
      ),
    );
  }

  // चार मुख्य Performance Metrics
  Widget _performanceGrid(Map<String, dynamic> data, dynamic language) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.75,
      children: [
        _metricCard(
          language.text(hi: 'कुल टेस्ट', en: 'Total Tests'),
          '${data['total_tests'] ?? 0}',
          Icons.assignment_turned_in_outlined,
        ),
        _metricCard(
          language.text(hi: 'औसत स्कोर', en: 'Average Score'),
          '${_toDouble(data['average_percentage']).toStringAsFixed(1)}%',
          Icons.trending_up_rounded,
        ),
        _metricCard(
          language.text(hi: 'Accuracy', en: 'Accuracy'),
          '${_toDouble(data['accuracy']).toStringAsFixed(1)}%',
          Icons.gps_fixed_rounded,
        ),
        _metricCard(
          language.text(hi: 'Attempted प्रश्न', en: 'Attempted Questions'),
          '${data['attempted_questions'] ?? 0}',
          Icons.edit_note_rounded,
        ),
      ],
    );
  }

  Widget _metricCard(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: context.tk.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: context.tk.primarySoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: context.tk.primary, size: 23),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: context.tk.primary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: context.tk.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Study Streak और पिछले सात दिनों की Activity
  Widget _studyStreakCard(Map<String, dynamic> data, dynamic language) {
    final activity =
        data['daily_activity'] as Map<DateTime, Map<String, int>>? ?? {};
    final days = data['last_seven_days'] as List<DateTime>? ?? [];
    final maxTests = days.fold<int>(1, (maximum, day) {
      final count = activity[day]?['tests'] ?? 0;
      return count > maximum ? count : maximum;
    });

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.tk.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                color: context.tk.accent,
                size: 28,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  language.text(
                    hi: 'आपकी Study Streak',
                    en: 'Your Study Streak',
                  ),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: context.tk.primary,
                  ),
                ),
              ),
              Text(
                '${data['current_streak'] ?? 0} ${language.text(hi: 'दिन', en: 'days')}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: context.tk.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            language.text(
              hi: 'सबसे लंबी Streak: ${data['longest_streak'] ?? 0} दिन  •  Active Days: ${data['active_days'] ?? 0}',
              en: 'Longest streak: ${data['longest_streak'] ?? 0} days  •  Active days: ${data['active_days'] ?? 0}',
            ),
            style: TextStyle(fontSize: 12, color: context.tk.textSecondary),
          ),
          const SizedBox(height: 17),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: days.map((day) {
              final count = activity[day]?['tests'] ?? 0;
              final isActive = count > 0;
              final height = isActive ? 14.0 + (count / maxTests) * 28 : 8.0;

              return Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 44,
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        height: height,
                        width: 18,
                        decoration: BoxDecoration(
                          color: isActive
                              ? context.tk.accent
                              : context.tk.border,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _weekdayLabel(day.weekday, language),
                      style: TextStyle(
                        fontSize: 10,
                        color: context.tk.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  String _weekdayLabel(int weekday, dynamic language) {
    const hindi = ['सोम', 'मंगल', 'बुध', 'गुरु', 'शुक्र', 'शनि', 'रवि'];
    const english = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return language.isHindi ? hindi[weekday - 1] : english[weekday - 1];
  }

  // प्रत्येक Exam की Attempts और Average Percentage दिखाएँ

  // हाल के पाँच Submitted Test Results
  Widget _recentResults(Map<String, dynamic> data, dynamic language) {
    final recent = data['recent_attempts'] as List<dynamic>? ?? [];

    if (recent.isEmpty) {
      return _emptyMessage(
        language.text(
          hi: 'अभी कोई Test Result उपलब्ध नहीं है।',
          en: 'No test results available yet.',
        ),
      );
    }

    return Column(
      children: recent.map((item) {
        final attempt = Map<String, dynamic>.from(item as Map);
        final obtained = _toDouble(attempt['obtained_marks']);
        final total = _toDouble(attempt['total_marks']);
        final dateValue = attempt['submitted_at'] ?? attempt['started_at'];
        final dateText = dateValue == null
            ? ''
            : _formatDate(DateTime.parse(dateValue.toString()).toLocal());

        return Container(
          margin: const EdgeInsets.only(bottom: 9),
          decoration: BoxDecoration(
            color: context.tk.surface,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: context.tk.border),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: context.tk.primarySoft,
              child: Icon(
                Icons.assignment_turned_in_rounded,
                color: context.tk.primary,
              ),
            ),
            // लंबे Test Name को दो Lines तक दिखाएँ और भाषा के अनुसार Title चुनें
            title: Text(
              () {
                final hi = (attempt['test_title_hi'] ?? '').toString().trim();
                final fallback = (attempt['test_title'] ?? '').toString().trim();
                final en = (attempt['test_title_en'] ?? '').toString().trim();
                if (hi.isNotEmpty) return hi;
                if (fallback.isNotEmpty) return fallback;
                return en.isNotEmpty ? en : 'Test';
              }(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, height: 1.2),
            ),
            subtitle: Text(dateText),
            trailing: Text(
              '${obtained.toStringAsFixed(2)} / ${total.toStringAsFixed(2)}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: obtained < 0 ? context.tk.error : context.tk.primary,
              ),
            ),
            // जिस Attempt पर Tap किया है, उसी का Result खोलें
            onTap: () {
              final hi = (attempt['test_title_hi'] ?? '').toString().trim();
              final fallback = (attempt['test_title'] ?? '').toString().trim();
              final en = (attempt['test_title_en'] ?? '').toString().trim();
              final localizedTitle = hi.isNotEmpty
                  ? hi
                  : (fallback.isNotEmpty ? fallback : (en.isNotEmpty ? en : 'Test'));
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ResultScreen(
                    attemptId: attempt['id'] as String,
                    testTitle: localizedTitle,
                  ),
                ),
              );
            },
          ),
        );
      }).toList(),
    );
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Widget _emptyMessage(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Text(message, style: TextStyle(color: context.tk.textSecondary)),
    );
  }

  // प्रत्येक परीक्षा का Card
  // PYQ के वास्तविक Exam Name/Year के आधार पर प्रगति दिखाएँ।
  Widget _examProgressSection(Map<String, dynamic> data, dynamic language) {
    final exams = data['exam_progress'] as List<dynamic>? ?? [];
    if (exams.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          language.text(hi: 'परीक्षा-वार प्रगति', en: 'Exam-wise Progress'),
        ),
        const SizedBox(height: 10),
        ...exams.take(4).map((item) {
          final exam = Map<String, dynamic>.from(item as Map);
          final attempts = _toInt(exam['attempts']);
          final average = _toDouble(exam['average_percentage']);
          final progress = (average / 100).clamp(0.0, 1.0).toDouble();

          return Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 9),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.tk.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.tk.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        (exam['name'] ?? '').toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.tk.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${average.toStringAsFixed(1)}%',
                      style: TextStyle(
                        color: context.tk.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: context.tk.border,
                    color: context.tk.accent,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  language.text(
                    hi: '$attempts टेस्ट • ${_toInt(exam['attempted'])} प्रश्न हल किए',
                    en: '$attempts tests • ${_toInt(exam['attempted'])} questions attempted',
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    color: context.tk.textSecondary,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget examCard(Map<String, dynamic> exam) {
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(15),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 15,
            vertical: 7,
          ),
          leading: Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: context.tk.primarySoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              exam['icon'] as IconData,
              color: context.tk.primary,
            ),
          ),
          title: Text(
            exam['name'] as String,
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text(exam['sub'] as String),
          trailing: Icon(Icons.arrow_forward_ios_rounded, size: 16),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ExamDetailScreen(
                  examId: exam['id'] as String,
                  examName: exam['name'],
                  description: exam['sub'],
                  testCount: exam['tests'],
                  icon: exam['icon'],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // दैनिक अभ्यास का सुझाव (हर दिन बदलता हुआ + टैप पर अगला सुझाव)
  Widget _studyTip(dynamic language) {
    const tips = [
      (
        hi: 'रोज़ कम से कम 1 डेली क्विज दें और अपनी Study Streak बनाए रखें।',
        en: 'Attempt at least 1 Daily Quiz every day to keep your study streak alive.',
      ),
      (
        hi: 'हर टेस्ट के बाद रिवीजन हब में गलत प्रश्नों को दोबारा हल करें — यही स्कोर बढ़ाता है।',
        en: 'Re-solve wrong questions in Revision Hub after every test — that drives score growth.',
      ),
      (
        hi: 'नेगेटिव मार्किंग वाले पेपर में तुक्का न लगाएँ; पहले पक्के प्रश्न हल करें।',
        en: 'Avoid guessing in negative-marking papers; lock in your certain answers first.',
      ),
      (
        hi: 'कठिन और महत्वपूर्ण प्रश्नों को बुकमार्क करें ताकि परीक्षा से पहले त्वरित रिवीजन हो सके।',
        en: 'Bookmark tricky questions so you can do rapid revision right before the exam.',
      ),
      (
        hi: 'पिछले वर्षों के प्रश्न (PYQ) हल करने से परीक्षा पैटर्न और महत्वपूर्ण टॉपिक साफ होते हैं।',
        en: 'Solving PYQ papers reveals real exam patterns and high-weightage topics.',
      ),
      (
        hi: 'एनालिटिक्स में अपने सबसे कमजोर विषय की पहचान करें और आज उसी के 15 प्रश्न हल करें।',
        en: 'Check Analytics for your weakest subject and practice 15 focused questions today.',
      ),
      (
        hi: 'तेज़ गति से ज़्यादा सटीकता (Accuracy) मायने रखती है — हर विकल्प ध्यान से पढ़ें।',
        en: 'Accuracy beats blind speed — read every option carefully before locking your choice.',
      ),
    ];

    final index = (DateTime.now().day + _tipOffset) % tips.length;
    final tip = tips[index];

    return Material(
      color: context.tk.goldSoft,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => setState(() => _tipOffset++),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Icon(
                Icons.lightbulb_outline_rounded,
                color: context.tk.accent,
                size: 26,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      language.text(hi: 'आज की तैयारी टिप', en: 'Daily Study Tip'),
                      style: TextStyle(
                        color: context.tk.accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      language.text(hi: tip.hi, en: tip.en),
                      style: TextStyle(
                        color: context.tk.warning,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: context.tk.accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}