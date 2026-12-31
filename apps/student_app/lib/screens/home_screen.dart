import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'testkosh_theme.dart';
import '../widgets/tk_skeleton.dart';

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
import '../widgets/resume_test_card.dart';
import '../widgets/live_mock_card.dart';
import '../widgets/exam_countdown_card.dart';
part 'home/home_dashboard_cards.dart';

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

    final result = <String, dynamic>{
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

    try {
      final prefs = await SharedPreferences.getInstance();
      final serializable = <String, dynamic>{
        ...result,
        'daily_activity': {
          for (final entry in dailyActivity.entries)
            entry.key.toIso8601String(): entry.value,
        },
        'last_seven_days': lastSevenDays.map((d) => d.toIso8601String()).toList(),
        '_cached_at': DateTime.now().toIso8601String(),
      };
      await prefs.setString('tk_dashboard_cache_v1', jsonEncode(serializable));
    } catch (_) {
      // Cache write failure should never block dashboard rendering.
    }

    return result;
  }

  Future<Map<String, dynamic>?> _loadCachedDashboard() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('tk_dashboard_cache_v1');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final rawDaily = decoded['daily_activity'] as Map<String, dynamic>? ?? {};
      final dailyActivity = <DateTime, Map<String, int>>{
        for (final entry in rawDaily.entries)
          DateTime.parse(entry.key): {
            'tests': _toInt((entry.value as Map)['tests']),
            'questions': _toInt((entry.value as Map)['questions']),
            'correct': _toInt((entry.value as Map)['correct']),
          },
      };
      final rawDays = decoded['last_seven_days'] as List? ?? [];
      final lastSevenDays = rawDays.map((s) => DateTime.parse(s.toString())).toList();
      return {
        ...decoded,
        'daily_activity': dailyActivity,
        'last_seven_days': lastSevenDays,
        '_is_offline_cache': true,
      };
    } catch (_) {
      return null;
    }
  }

  Widget _weakAreasCard(Map<String, dynamic> data, LanguageService language) {
    final wrongCount = _toInt(data['wrong_answers']);
    if (wrongCount <= 0) return const SizedBox.shrink();
    final accuracy = _toDouble(data['accuracy']).toStringAsFixed(0);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: _homeActionCard(
        icon: Icons.bolt_rounded,
        title: language.text(
          hi: 'कमज़ोर प्रश्नों का अभ्यास',
          en: 'Practice Weak Areas',
        ),
        subtitle: language.text(
          hi: '$wrongCount गलत उत्तर • Accuracy $accuracy%',
          en: '$wrongCount wrong answers • Accuracy $accuracy%',
        ),
        actionLabel: language.text(hi: 'रिवीजन शुरू करें', en: 'Revise Now'),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const RevisionScreen()),
        ),
      ),
    );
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
          return const TkSkeletonList(itemCount: 4, showHeroCard: true);
        }

        if (snapshot.hasError) {
          return FutureBuilder<Map<String, dynamic>?>(
            future: _loadCachedDashboard(),
            builder: (ctx, cacheSnap) {
              if (cacheSnap.connectionState == ConnectionState.waiting) {
                return const TkSkeletonList(itemCount: 3, showHeroCard: true);
              }
              final cached = cacheSnap.data;
              if (cached == null) return _dashboardError(language);
              return RefreshIndicator(
                onRefresh: _refreshDashboard,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: this.context.tk.surfaceSoft,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: this.context.tk.border),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.cloud_off_rounded, size: 17, color: this.context.tk.accent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                language.text(
                                  hi: 'इंटरनेट धीमा/बंद है — पुराना सेव डेटा दिखाया जा रहा है।',
                                  en: 'Offline — showing last saved dashboard data.',
                                ),
                                style: TextStyle(fontSize: 12, color: this.context.tk.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _welcomeCard(cached, language),
                      const SizedBox(height: 16),
                      _performanceGrid(cached, language),
                      _weakAreasCard(cached, language),
                    ],
                  ),
                ),
              );
            },
          );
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
                ResumeTestCard(key: ValueKey(dashboardFuture)),
                LiveMockCard(key: ValueKey('live-$dashboardFuture')),
                const ExamCountdownCard(),
                // Quick Access को Welcome Card के तुरंत बाद रखें।
                _quickStartCard(language),
                const SizedBox(height: 14),
                _homeActionCard(
                  icon: Icons.assignment_rounded,
                  title: 'Mock Test',
                  subtitle: language.text(hi: 'पूरी परीक्षा जैसा अभ्यास', en: 'Full exam practice'),
                  actionLabel: language.text(hi: 'टेस्ट देखें', en: 'View Tests'),
                  onTap: () => _openTestCategory(
                    testType: 'mock_test',
                    titleHindi: 'मॉक टेस्ट',
                    titleEnglish: 'Mock Tests',
                    descriptionHindi: 'पूरी परीक्षा जैसे टेस्ट का अभ्यास करें।',
                    descriptionEnglish: 'Practice full exam-style tests.',
                    icon: Icons.assignment_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                _continueLearningCard(language),
                const SizedBox(height: 10),
                _dailyStudyGoalCard(data, language),
                _weakAreasCard(data, language),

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
  void _setSelectedTab(int index) {
    if (!mounted) return;
    setState(() => selectedIndex = index);
  }

  void _advanceStudyTip() {
    if (!mounted) return;
    setState(() => _tipOffset++);
  }
}