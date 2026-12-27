import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/language_service.dart';
import 'performance_analytics_screen.dart';
import 'testkosh_theme.dart';

/// TestKosh Professional & Interactive Student Leaderboard
class LeaderboardScreen extends StatefulWidget {
  final bool showAppBar;
  final String? initialTestId;

  const LeaderboardScreen({
    super.key,
    this.showAppBar = true,
    this.initialTestId,
  });

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _errorMessage;

  // Filters & Interactive Modes
  String _timeframe = 'all'; // 'weekly' | 'monthly' | 'all'
  String _rankingMetric = 'marks'; // 'marks' | 'accuracy'
  String? _selectedTestId;
  String _leaderboardScope = 'overall';
  String? _selectedSubjectId;
  String? _selectedExamName;
  String _searchQuery = '';

  List<Map<String, dynamic>> _availableTests = [];
  List<Map<String, dynamic>> _availableSubjects = [];
  List<String> _availableExamNames = [];
  List<_LeaderboardEntry> _entries = [];

  Color get navy => context.tk.primary;
  Color get orange => context.tk.accent;

  @override
  void initState() {
    super.initState();
    _selectedTestId = widget.initialTestId;
    _loadInitialData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    await Future.wait([
      _loadPublishedTests(),
      _loadFilterOptions(),
    ]);
    await _loadLeaderboard();
  }

  Future<void> _loadPublishedTests() async {
    try {
      final rows = await _supabase
          .from('tests')
          .select('id, title, title_hi, title_en')
          .eq('is_published', true)
          .order('created_at', ascending: false)
          .limit(60);

      final Map<String, Map<String, dynamic>> uniqueById = {};
      for (final raw in (rows as List)) {
        final item = Map<String, dynamic>.from(raw as Map);
        final id = item['id']?.toString() ?? '';
        if (id.isNotEmpty) {
          uniqueById[id] = item;
        }
      }

      final selectedId = _selectedTestId;
      if (selectedId != null &&
          selectedId.isNotEmpty &&
          !uniqueById.containsKey(selectedId)) {
        final singleRow = await _supabase
            .from('tests')
            .select('id, title, title_hi, title_en')
            .eq('id', selectedId)
            .maybeSingle();
        if (singleRow != null) {
          final map = Map<String, dynamic>.from(singleRow as Map);
          final id = map['id']?.toString() ?? '';
          if (id.isNotEmpty) {
            uniqueById[id] = map;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _availableTests = uniqueById.values.toList();
      });
    } catch (_) {
      // Test filter optional hai
    }
  }

  Future<void> _loadFilterOptions() async {
    try {
      final subjects = await _supabase.from('subjects')
          .select('id, name, name_hi, name_en').eq('is_active', true)
          .order('sort_order').limit(200);
      final exams = await _supabase.from('tests')
          .select('original_exam_name').eq('is_published', true)
          .not('original_exam_name', 'is', null).limit(500);
      final names = <String>{};
      for (final row in exams as List) {
        final name = (row as Map)['original_exam_name']?.toString().trim() ?? '';
        if (name.isNotEmpty) names.add(name);
      }
      if (!mounted) return;
      setState(() {
        _availableSubjects = (subjects as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _availableExamNames = names.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      });
    } catch (error) {
      debugPrint('LEADERBOARD FILTER OPTIONS ERROR: $error');
    }
  }

  String _localizedSubjectName(Map<String, dynamic> subject, LanguageService language) {
    final hi = subject['name_hi']?.toString().trim() ?? '';
    final en = subject['name_en']?.toString().trim() ?? '';
    final fallback = subject['name']?.toString().trim() ?? '';
    return language.isHindi ? (hi.isNotEmpty ? hi : (fallback.isNotEmpty ? fallback : en))
        : (en.isNotEmpty ? en : (fallback.isNotEmpty ? fallback : hi));
  }

  Future<void> _loadLeaderboard() async {
    if ((_leaderboardScope == 'subject' && _selectedSubjectId == null) ||
        (_leaderboardScope == 'exam' && _selectedExamName == null)) {
      if (mounted) setState(() { _entries = []; _isLoading = false; _errorMessage = null; });
      return;
    }
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final currentUser = _supabase.auth.currentUser;
      if (currentUser == null) {
        throw Exception('Not authenticated');
      }

      List<_LeaderboardEntry> parsedEntries = [];

      // 1. Pehle Supabase RPC 'get_student_leaderboard' try karein
      try {
        final rpcResponse = await _supabase.rpc(
          'get_student_leaderboard_v2',
          params: {
            'p_timeframe': _timeframe,
            'p_test_id': _selectedTestId,
            'p_subject_id': _leaderboardScope == 'subject' ? _selectedSubjectId : null,
            'p_exam_name': _leaderboardScope == 'exam' ? _selectedExamName : null,
          },
        );

        if (rpcResponse is List) {
          parsedEntries = rpcResponse
              .map((row) => _LeaderboardEntry.fromMap(
                    Map<String, dynamic>.from(row as Map),
                    currentUserId: currentUser.id,
                  ))
              .toList();
        }
      } catch (_) {
        // 2. Fallback: Direct tables se calculate karein
        parsedEntries = await _computeLeaderboardFallback(currentUser);
      }

      _sortAndAssignRanks(parsedEntries);

      if (!mounted) return;
      setState(() {
        _entries = parsedEntries;
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('LEADERBOARD LOAD ERROR: $error');
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString();
        _isLoading = false;
      });
    }
  }

  Future<List<_LeaderboardEntry>> _computeLeaderboardFallback(
    User currentUser,
  ) async {
    final now = DateTime.now().toUtc();
    DateTime? cutoff;
    if (_timeframe == 'weekly') {
      cutoff = now.subtract(const Duration(days: 7));
    } else if (_timeframe == 'monthly') {
      cutoff = now.subtract(const Duration(days: 30));
    }

    var query = _supabase
        .from('test_attempts')
        .select(
          'user_id, test_id, obtained_marks, total_marks, '
          'attempted_questions, correct_answers, wrong_answers, '
          'time_taken_seconds, submitted_at, created_at',
        )
        .eq('status', 'submitted');

    var testsQuery = _supabase.from('tests').select('id').eq('is_published', true);
    if (_leaderboardScope == 'subject' && _selectedSubjectId != null) {
      testsQuery = testsQuery.eq('subject_id', _selectedSubjectId!);
    }
    if (_leaderboardScope == 'exam' && _selectedExamName != null) {
      testsQuery = testsQuery.eq('original_exam_name', _selectedExamName!);
    }
    final testRows = await testsQuery;
    final ids = (testRows as List).map((row) => (row as Map)['id'].toString()).toList();
    if (ids.isEmpty) return [];
    query = query.inFilter('test_id', ids);
    if (_selectedTestId != null && _selectedTestId!.isNotEmpty) {
      query = query.eq('test_id', _selectedTestId!);
    }
    if (cutoff != null) {
      query = query.gte('submitted_at', cutoff.toIso8601String());
    }

    final attemptRows = await query.order('submitted_at', ascending: false);
    final attempts = (attemptRows as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();

    if (attempts.isEmpty) return [];

    final Map<String, List<Map<String, dynamic>>> attemptsByUser = {};
    for (final attempt in attempts) {
      final uid = attempt['user_id']?.toString();
      if (uid == null || uid.isEmpty) continue;
      attemptsByUser.putIfAbsent(uid, () => []).add(attempt);
    }

    final userIds = attemptsByUser.keys.toList();
    final Map<String, String> userNames = {};
    try {
      final profileRows = await _supabase
          .from('profiles')
          .select('id, full_name')
          .inFilter('id', userIds);
      for (final row in profileRows as List) {
        final map = Map<String, dynamic>.from(row as Map);
        final id = map['id']?.toString() ?? '';
        final name = map['full_name']?.toString().trim() ?? '';
        if (id.isNotEmpty && name.isNotEmpty) {
          userNames[id] = name;
        }
      }
    } catch (_) {}

    final currentMetaName =
        currentUser.userMetadata?['full_name']?.toString().trim() ?? '';
    if (currentMetaName.isNotEmpty && !userNames.containsKey(currentUser.id)) {
      userNames[currentUser.id] = currentMetaName;
    }

    final List<_LeaderboardEntry> results = [];

    attemptsByUser.forEach((uid, userAttempts) {
      // Keep only the best normalized attempt per test (retakes do not inflate totals).
      final bestByTest = <String, Map<String, dynamic>>{};
      for (final attempt in userAttempts) {
        final testId = attempt['test_id']?.toString() ?? '';
        if (testId.isEmpty) continue;
        final currentBest = bestByTest[testId];
        final pct = _attemptPercentage(attempt);
        final oldPct = currentBest == null ? -1.0 : _attemptPercentage(currentBest);
        final seconds = (attempt['time_taken_seconds'] as num?)?.toInt() ?? 999999;
        final oldSeconds = (currentBest?['time_taken_seconds'] as num?)?.toInt() ?? 999999;
        if (currentBest == null || pct > oldPct || (pct == oldPct && seconds < oldSeconds)) {
          bestByTest[testId] = attempt;
        }
      }
      final bestAttempts = bestByTest.values.toList();
      if (bestAttempts.isEmpty) return;
      double percentageSum = 0;
      int attemptedSum = 0, correctSum = 0, wrongSum = 0, timeSum = 0;
      for (final best in bestAttempts) {
        percentageSum += _attemptPercentage(best);
        attemptedSum += (best['attempted_questions'] as num?)?.toInt() ?? 0;
        correctSum += (best['correct_answers'] as num?)?.toInt() ?? 0;
        wrongSum += (best['wrong_answers'] as num?)?.toInt() ?? 0;
        timeSum += (best['time_taken_seconds'] as num?)?.toInt() ?? 0;
      }
      final scorePct = percentageSum / bestAttempts.length;
      final accuracy = attemptedSum > 0 ? (correctSum / attemptedSum) * 100.0 : 0.0;
      final rawName = userNames[uid];
      final fallbackLabel = uid == currentUser.id ? 'You' :
          'Aspirant #${uid.substring(0, uid.length >= 4 ? 4 : uid.length).toUpperCase()}';
      results.add(_LeaderboardEntry(
        userId: uid,
        fullName: (rawName != null && rawName.isNotEmpty) ? rawName : fallbackLabel,
        testsCount: bestAttempts.length,
        obtainedMarks: scorePct,
        totalMarks: 100,
        correctAnswers: correctSum,
        wrongAnswers: wrongSum,
        attemptedQuestions: attemptedSum,
        accuracy: accuracy,
        scorePercentage: scorePct,
        timeTakenSeconds: timeSum,
        isCurrentUser: uid == currentUser.id,
      ));
    });

    return results;
  }

  double _attemptPercentage(Map<String, dynamic> attempt) {
    final obtained = (attempt['obtained_marks'] as num?)?.toDouble() ?? 0;
    final total = (attempt['total_marks'] as num?)?.toDouble() ?? 0;
    return total > 0 ? (obtained / total) * 100 : 0;
  }

  void _sortAndAssignRanks(List<_LeaderboardEntry> list) {
    list.sort((a, b) {
      if (_rankingMetric == 'accuracy') {
        final accCmp = b.accuracy.compareTo(a.accuracy);
        if (accCmp != 0) return accCmp;
        return b.scorePercentage.compareTo(a.scorePercentage);
      } else {
        final marksCmp = b.scorePercentage.compareTo(a.scorePercentage);
        if (marksCmp != 0) return marksCmp;
        final accCmp = b.accuracy.compareTo(a.accuracy);
        if (accCmp != 0) return accCmp;
        return a.timeTakenSeconds.compareTo(b.timeTakenSeconds);
      }
    });

    for (var i = 0; i < list.length; i++) {
      list[i].rank = i + 1;
    }
  }

  void _changeRankingMetric(String metric) {
    if (_rankingMetric == metric) return;
    setState(() {
      _rankingMetric = metric;
      _sortAndAssignRanks(_entries);
    });
  }

  String _localizedTestTitle(
    Map<String, dynamic> test,
    LanguageService language,
  ) {
    final hi = test['title_hi']?.toString().trim() ?? '';
    final en = test['title_en']?.toString().trim() ?? '';
    final fallback = test['title']?.toString().trim() ?? 'Test';
    if (language.isHindi) {
      return hi.isNotEmpty ? hi : (fallback.isNotEmpty ? fallback : en);
    }
    return en.isNotEmpty ? en : (fallback.isNotEmpty ? fallback : hi);
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final language = LanguageService.of(context);

    final query = _searchQuery.trim().toLowerCase();
    final filteredEntries = query.isEmpty
        ? _entries
        : _entries
            .where((e) => e.fullName.toLowerCase().contains(query))
            .toList();

    final currentUserEntry =
        _entries.where((e) => e.isCurrentUser).firstOrNull;

    return Scaffold(
      backgroundColor: tk.background,
      appBar: widget.showAppBar
          ? AppBar(
              backgroundColor: tk.header,
              foregroundColor: tk.onHeader,
              elevation: 0,
              title: Text(
                language.text(hi: 'लीडरबोर्ड', en: 'Leaderboard'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              actions: [
                IconButton(
                  tooltip: language.text(
                    hi: 'मेरा एनालिटिक्स',
                    en: 'My Analytics',
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PerformanceAnalyticsScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.insights_rounded),
                ),
                IconButton(
                  tooltip: language.text(hi: 'रीफ्रेश करें', en: 'Refresh'),
                  onPressed: _isLoading ? null : _loadLeaderboard,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            )
          : null,
      body: RefreshIndicator(
        color: orange,
        onRefresh: _loadLeaderboard,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeroBanner(language, currentUserEntry),
                    const SizedBox(height: 12),
                    _buildTimeframeTabs(language),
                    const SizedBox(height: 10),
                    _buildFilterAndMetricRow(language),
                    const SizedBox(height: 12),
                    if (_entries.length > 3) ...[
                      _buildSearchField(language),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ),
            if (_isLoading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_errorMessage != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildErrorState(language),
              )
            else if (_entries.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildEmptyState(language),
              )
            else ...[
              if (query.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
                    child: _buildTopThreePodium(
                      _entries.take(3).toList(),
                      language,
                    ),
                  ),
                ),
              // Agar user Top-3 ke bahar hai (ya search kar raha hai) tabhi full standing card dikhayein
              if (currentUserEntry != null &&
                  (currentUserEntry.rank > 3 || query.isNotEmpty))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: _buildMyStandingCard(currentUserEntry, language),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          query.isEmpty
                              ? language.text(
                                  hi: 'सभी प्रतिभागियों की रैंकिंग (${_entries.length})',
                                  en: 'All Aspirant Rankings (${_entries.length})',
                                )
                              : language.text(
                                  hi: 'खोज परिणाम (${filteredEntries.length})',
                                  en: 'Search Results (${filteredEntries.length})',
                                ),
                          style: TextStyle(
                            color: navy,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        _rankingMetric == 'marks'
                            ? language.text(hi: 'औसत स्कोर %', en: 'Average Score %')
                            : language.text(hi: 'सटीकता %', en: 'Accuracy %'),
                        style: TextStyle(
                          color: tk.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (filteredEntries.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Center(
                      child: Text(
                        language.text(
                          hi: 'इस नाम का कोई विद्यार्थी नहीं मिला।',
                          en: 'No student found matching your search.',
                        ),
                        style: TextStyle(color: tk.textSecondary),
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                  sliver: SliverList.builder(
                    itemCount: filteredEntries.length,
                    itemBuilder: (context, index) {
                      final entry = filteredEntries[index];
                      return _buildRankRow(entry, language);
                    },
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  // Top Header Card with Quick Analytics Shortcut
  Widget _buildHeroBanner(
    LanguageService language,
    _LeaderboardEntry? myEntry,
  ) {
    final tk = context.tk;
    final count = _entries.length;
    final aspirantWord = count == 1 ? 'Aspirant' : 'Aspirants';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [tk.header, tk.header],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: navy.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.emoji_events_rounded,
              color: tk.accent,
              size: 26,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  language.text(
                    hi: 'TestKosh लीडरबोर्ड',
                    en: 'TestKosh Leaderboard',
                  ),
                  style: TextStyle(
                    color: tk.onHeader,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  myEntry != null
                      ? language.text(
                          hi: 'आपकी रैंक #${myEntry.rank} • कुल $count प्रतिभागी',
                          en: 'Your Rank #${myEntry.rank} • $count $aspirantWord',
                        )
                      : language.text(
                          hi: 'टेस्ट दें और टॉप रैंकर्स में अपनी जगह बनाएँ!',
                          en: 'Attempt tests & claim your spot on the podium!',
                        ),
                  style: TextStyle(
                    color: tk.onHeader.withValues(alpha: 0.85),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          TextButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PerformanceAnalyticsScreen(),
                ),
              );
            },
            style: TextButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.15),
              foregroundColor: tk.onHeader,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            icon: const Icon(Icons.insights_rounded, size: 16),
            label: Text(
              language.text(hi: 'रिपोर्ट', en: 'Stats'),
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  // Weekly / Monthly / All-Time Segmented Tabs
  Widget _buildTimeframeTabs(LanguageService language) {
    final tk = context.tk;
    final tabs = [
      ('weekly', language.text(hi: 'इस सप्ताह', en: 'This Week')),
      ('monthly', language.text(hi: 'इस माह', en: 'This Month')),
      ('all', language.text(hi: 'ऑल-टाइम', en: 'All-Time')),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: tk.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tk.border),
      ),
      child: Row(
        children: tabs.map((tab) {
          final selected = _timeframe == tab.$1;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                if (_timeframe == tab.$1) return;
                setState(() => _timeframe = tab.$1);
                _loadLeaderboard();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: selected ? navy : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  tab.$2,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected ? tk.onPrimary : tk.textSecondary,
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // Overall, subject-wise, exam-wise and individual-test filters.
  Widget _buildFilterAndMetricRow(LanguageService language) {
    final tk = context.tk;
    Widget dropdown<T>({required T? value, required List<DropdownMenuItem<T?>> items, required ValueChanged<T?> onChanged}) {
      return Container(height: 43, padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: tk.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: tk.border)),
        child: DropdownButtonHideUnderline(child: DropdownButton<T?>(value: value, isExpanded: true,
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: navy),
          style: TextStyle(color: tk.textPrimary, fontSize: 12, fontWeight: FontWeight.w600), items: items, onChanged: onChanged)));
    }
    final scopeItems = <DropdownMenuItem<String?>>[
      DropdownMenuItem(value: 'overall', child: Text(language.text(hi: 'Overall Ranking', en: 'Overall Ranking'))),
      DropdownMenuItem(value: 'subject', child: Text(language.text(hi: 'विषय अनुसार', en: 'Subject-wise'))),
      DropdownMenuItem(value: 'exam', child: Text(language.text(hi: 'परीक्षा अनुसार', en: 'Exam-wise'))),
    ];
    final subjectItems = <DropdownMenuItem<String?>>[
      DropdownMenuItem(value: null, child: Text(language.text(hi: 'विषय चुनें', en: 'Select Subject'))),
      ..._availableSubjects.map((e) => DropdownMenuItem<String?>(value: e['id'].toString(), child: Text(_localizedSubjectName(e, language), overflow: TextOverflow.ellipsis))),
    ];
    final examItems = <DropdownMenuItem<String?>>[
      DropdownMenuItem(value: null, child: Text(language.text(hi: 'परीक्षा चुनें', en: 'Select Exam'))),
      ..._availableExamNames.map((e) => DropdownMenuItem<String?>(value: e, child: Text(e, overflow: TextOverflow.ellipsis))),
    ];
    final selectedTestExists = _selectedTestId != null &&
        _availableTests.any((test) => test['id']?.toString() == _selectedTestId);
    final testItems = <DropdownMenuItem<String?>>[
      DropdownMenuItem(value: null, child: Text(language.text(hi: 'सभी टेस्ट', en: 'All Tests'))),
      // Result screen se aayi selected test ID ko async list load hone tak bhi valid rakhein.
      if (_selectedTestId != null && !selectedTestExists)
        DropdownMenuItem<String?>(
          value: _selectedTestId,
          child: Text(
            language.text(hi: 'टेस्ट लोड हो रहा है...', en: 'Loading selected test...'),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ..._availableTests.map((e) => DropdownMenuItem<String?>(value: e['id'].toString(), child: Text(_localizedTestTitle(e, language), overflow: TextOverflow.ellipsis))),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      dropdown<String>(value: _leaderboardScope, items: scopeItems, onChanged: (v) {
        if (v == null) return;
        setState(() { _leaderboardScope = v; _selectedTestId = null; _selectedSubjectId = null; _selectedExamName = null; });
        if (v == 'overall') {
          _loadLeaderboard();
        } else {
          setState(() { _entries = []; _isLoading = false; _errorMessage = null; });
        }
      }),
      if (_leaderboardScope == 'subject') ...[const SizedBox(height: 8), dropdown<String>(value: _selectedSubjectId, items: subjectItems, onChanged: (v) {
        setState(() { _selectedSubjectId = v; _selectedTestId = null; }); if (v != null) _loadLeaderboard();
      })],
      if (_leaderboardScope == 'exam') ...[const SizedBox(height: 8), dropdown<String>(value: _selectedExamName, items: examItems, onChanged: (v) {
        setState(() { _selectedExamName = v; _selectedTestId = null; }); if (v != null) _loadLeaderboard();
      })],
      const SizedBox(height: 8),
      Row(children: [Expanded(child: dropdown<String>(value: _selectedTestId, items: testItems, onChanged: (v) { setState(() => _selectedTestId = v); _loadLeaderboard(); })),
        const SizedBox(width: 8),
        Container(height: 43, padding: const EdgeInsets.all(3), decoration: BoxDecoration(color: tk.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: tk.border)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _metricChip(label: language.text(hi: 'स्कोर %', en: 'Score %'), icon: Icons.stars_rounded, selected: _rankingMetric == 'marks', onTap: () => _changeRankingMetric('marks')),
            _metricChip(label: language.text(hi: 'सटीकता', en: 'Accuracy'), icon: Icons.gps_fixed_rounded, selected: _rankingMetric == 'accuracy', onTap: () => _changeRankingMetric('accuracy')),
          ])),
      ]),
    ]);
  }
  Widget _metricChip({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final tk = context.tk;
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? tk.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? navy : tk.textMuted,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: selected ? navy : tk.textSecondary,
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchField(LanguageService language) {
    final tk = context.tk;
    return TextField(
      controller: _searchController,
      onChanged: (value) => setState(() => _searchQuery = value),
      style: TextStyle(color: tk.textPrimary, fontSize: 13),
      decoration: InputDecoration(
        hintText: language.text(
          hi: 'विद्यार्थी का नाम खोजें...',
          en: 'Search aspirant name...',
        ),
        prefixIcon: Icon(Icons.search_rounded, color: navy, size: 20),
        suffixIcon: _searchQuery.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 11),
      ),
    );
  }

  // Interactive Top-3 Podium (#2 Left, #1 Center Elevated, #3 Right)
  // Jab #2 ya #3 khali ho to wahan "Open Spot" placeholder dikhega taaki Podium balanced lage
  Widget _buildTopThreePodium(
    List<_LeaderboardEntry> topThree,
    LanguageService language,
  ) {
    final tk = context.tk;
    final first = topThree.isNotEmpty ? topThree[0] : null;
    final second = topThree.length > 1 ? topThree[1] : null;
    final third = topThree.length > 2 ? topThree[2] : null;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
      decoration: BoxDecoration(
        color: tk.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tk.border),
        boxShadow: [
          BoxShadow(
            color: navy.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // #2 Silver Spot
              Expanded(
                child: second != null
                    ? _buildPodiumSpot(
                        entry: second,
                        rank: 2,
                        medalColor: const Color(0xFF94A3B8),
                        podiumHeight: 68,
                        avatarRadius: 24,
                        language: language,
                      )
                    : _buildEmptyPodiumSpot(
                        rank: 2,
                        medalColor: const Color(0xFF94A3B8),
                        podiumHeight: 68,
                        avatarRadius: 24,
                        language: language,
                      ),
              ),
              const SizedBox(width: 10),
              // #1 Gold Champion Spot
              Expanded(
                child: first != null
                    ? _buildPodiumSpot(
                        entry: first,
                        rank: 1,
                        medalColor: const Color(0xFFF59E0B),
                        podiumHeight: 88,
                        avatarRadius: 30,
                        isChampion: true,
                        language: language,
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(width: 10),
              // #3 Bronze Spot
              Expanded(
                child: third != null
                    ? _buildPodiumSpot(
                        entry: third,
                        rank: 3,
                        medalColor: const Color(0xFFD97706),
                        podiumHeight: 56,
                        avatarRadius: 22,
                        language: language,
                      )
                    : _buildEmptyPodiumSpot(
                        rank: 3,
                        medalColor: const Color(0xFFD97706),
                        podiumHeight: 56,
                        avatarRadius: 22,
                        language: language,
                      ),
              ),
            ],
          ),
          if (first != null && first.isCurrentUser) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: tk.accentSoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.auto_awesome_rounded, size: 16, color: orange),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      language.text(
                        hi: 'शानदार! आप इस लीडरबोर्ड में #1 स्थान पर हैं!',
                        en: 'Outstanding! You are leading at #1 on this board!',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: tk.textPrimary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPodiumSpot({
    required _LeaderboardEntry entry,
    required int rank,
    required Color medalColor,
    required double podiumHeight,
    required double avatarRadius,
    required LanguageService language,
    bool isChampion = false,
  }) {
    final tk = context.tk;
    final metricText = _rankingMetric == 'marks'
        ? '${entry.scorePercentage.toStringAsFixed(1)}%'
        : '${entry.accuracy.toStringAsFixed(1)}%';

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _showStudentDetailSheet(entry, language),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isChampion)
            const Icon(
              Icons.workspace_premium_rounded,
              color: Color(0xFFF59E0B),
              size: 25,
            )
          else
            const SizedBox(height: 20),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: medalColor, width: 2.5),
                  boxShadow: isChampion
                      ? [
                          BoxShadow(
                            color: medalColor.withValues(alpha: 0.30),
                            blurRadius: 10,
                          ),
                        ]
                      : null,
                ),
                child: CircleAvatar(
                  radius: avatarRadius,
                  backgroundColor: entry.isCurrentUser
                      ? navy
                      : medalColor.withValues(alpha: 0.16),
                  child: Text(
                    entry.initials,
                    style: TextStyle(
                      color: entry.isCurrentUser ? tk.onPrimary : navy,
                      fontWeight: FontWeight.w800,
                      fontSize: isChampion ? 17 : 13.5,
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: -7,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: medalColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '#$rank',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            entry.isCurrentUser
                ? '${entry.fullName} (${language.text(hi: 'आप', en: 'You')})'
                : entry.fullName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tk.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: isChampion ? 12.5 : 11.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            metricText,
            style: TextStyle(
              color: navy,
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 7),
          Container(
            height: podiumHeight,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  medalColor.withValues(alpha: 0.26),
                  medalColor.withValues(alpha: 0.07),
                ],
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              border: Border.all(
                color: medalColor.withValues(alpha: 0.42),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${entry.testsCount} ${language.text(hi: 'टेस्ट', en: 'Tests')}',
                  style: TextStyle(
                    color: tk.textPrimary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.accuracy.toStringAsFixed(0)}% Acc',
                  style: TextStyle(
                    color: tk.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Empty Podium Slot when fewer than 3 aspirants exist
  Widget _buildEmptyPodiumSpot({
    required int rank,
    required Color medalColor,
    required double podiumHeight,
    required double avatarRadius,
    required LanguageService language,
  }) {
    final tk = context.tk;
    return Opacity(
      opacity: 0.68,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 20),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: medalColor.withValues(alpha: 0.45),
                    width: 2,
                  ),
                ),
                child: CircleAvatar(
                  radius: avatarRadius,
                  backgroundColor: tk.surfaceSoft,
                  child: Icon(
                    Icons.person_outline_rounded,
                    color: tk.textMuted,
                    size: avatarRadius * 0.9,
                  ),
                ),
              ),
              Positioned(
                bottom: -7,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: medalColor.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '#$rank',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            language.text(hi: 'खाली स्थान', en: 'Open Spot'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tk.textSecondary,
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '—',
            style: TextStyle(
              color: tk.textMuted,
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 7),
          Container(
            height: podiumHeight,
            width: double.infinity,
            decoration: BoxDecoration(
              color: tk.surfaceSoft.withValues(alpha: 0.65),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              border: Border.all(color: tk.border),
            ),
            child: Center(
              child: Text(
                language.text(hi: 'प्रतीक्षा में', en: 'Waiting'),
                style: TextStyle(
                  color: tk.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Highlighted Card showing Logged-in Student's Standing & Next Target (when Rank > 3)
  Widget _buildMyStandingCard(
    _LeaderboardEntry myEntry,
    LanguageService language,
  ) {
    final tk = context.tk;
    String motivationText;
    if (myEntry.rank == 1) {
      motivationText = language.text(
        hi: 'शानदार! आप इस लीडरबोर्ड में #1 स्थान पर हैं!',
        en: 'Outstanding! You are leading at #1 on this board!',
      );
    } else {
      final above = _entries[myEntry.rank - 2];
      final diffMarks =
          (above.obtainedMarks - myEntry.obtainedMarks).clamp(0.1, 999999.0);
      motivationText = language.text(
        hi: 'रैंक #${myEntry.rank - 1} पर आने के लिए ${diffMarks.toStringAsFixed(1)} स्कोर % और चाहिए!',
        en: 'Just ${diffMarks.toStringAsFixed(1)} more score percentage points to reach Rank #${myEntry.rank - 1}!',
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tk.primarySoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: navy.withValues(alpha: 0.35), width: 1.3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: navy,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '#${myEntry.rank}',
                  style: TextStyle(
                    color: tk.onPrimary,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      language.text(
                        hi: 'आपकी वर्तमान स्थिति (${myEntry.fullName})',
                        en: 'Your Current Standing (${myEntry.fullName})',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: navy,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${myEntry.testsCount} ${language.text(hi: 'टेस्ट', en: 'Tests')}  •  '
                      '${myEntry.scorePercentage.toStringAsFixed(1)}% ${language.text(hi: 'स्कोर', en: 'Score')}  •  '
                      '${myEntry.accuracy.toStringAsFixed(1)}% ${language.text(hi: 'सटीकता', en: 'Accuracy')}',
                      style: TextStyle(
                        color: tk.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Icon(Icons.bolt_rounded, size: 16, color: orange),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  motivationText,
                  style: TextStyle(
                    color: tk.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Individual Student Row Card
  Widget _buildRankRow(_LeaderboardEntry entry, LanguageService language) {
    final tk = context.tk;
    final Color? badgeColor = switch (entry.rank) {
      1 => const Color(0xFFF59E0B),
      2 => const Color(0xFF94A3B8),
      3 => const Color(0xFFD97706),
      _ => null,
    };

    final primaryMetric = _rankingMetric == 'marks'
        ? '${entry.scorePercentage.toStringAsFixed(1)}%'
        : '${entry.accuracy.toStringAsFixed(1)}%';
    final secondaryMetric = _rankingMetric == 'marks'
        ? '${entry.testsCount} ${language.text(hi: 'टेस्ट', en: 'Tests')}'
        : '${entry.scorePercentage.toStringAsFixed(1)}% ${language.text(hi: 'स्कोर', en: 'Score')}';

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: entry.isCurrentUser ? tk.primarySoft : tk.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: entry.isCurrentUser ? navy : tk.border,
          width: entry.isCurrentUser ? 1.4 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => _showStudentDetailSheet(entry, language),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badgeColor != null
                      ? badgeColor.withValues(alpha: 0.16)
                      : tk.surfaceSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: badgeColor != null
                      ? Border.all(color: badgeColor, width: 1.2)
                      : null,
                ),
                child: Text(
                  '#${entry.rank}',
                  style: TextStyle(
                    color: badgeColor ?? navy,
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              CircleAvatar(
                radius: 19,
                backgroundColor:
                    entry.isCurrentUser ? navy : tk.primarySoft,
                child: Text(
                  entry.initials,
                  style: TextStyle(
                    color: entry.isCurrentUser ? tk.onPrimary : navy,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            entry.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tk.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        if (entry.isCurrentUser) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: orange,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              language.text(hi: 'आप', en: 'YOU'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${entry.testsCount} ${language.text(hi: 'टेस्ट', en: 'Tests')}  •  '
                      '${entry.correctAnswers} ${language.text(hi: 'सही उत्तर', en: 'Correct')}',
                      style: TextStyle(
                        color: tk.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    primaryMetric,
                    style: TextStyle(
                      color: navy,
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    secondaryMetric,
                    style: TextStyle(
                      color: tk.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Interactive Student Performance Breakdown Bottom Sheet
  void _showStudentDetailSheet(
    _LeaderboardEntry entry,
    LanguageService language,
  ) {
    final tk = context.tk;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: tk.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: tk.primarySoft,
                      child: Text(
                        entry.initials,
                        style: TextStyle(
                          color: navy,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.fullName,
                            style: TextStyle(
                              color: tk.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: tk.accentSoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              language.text(
                                hi: 'लीडरबोर्ड रैंक #${entry.rank}',
                                en: 'Leaderboard Rank #${entry.rank}',
                              ),
                              style: TextStyle(
                                color: orange,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _sheetStatBox(
                        label: language.text(hi: 'औसत स्कोर', en: 'Average Score'),
                        value: '${entry.scorePercentage.toStringAsFixed(1)}%',
                        color: navy,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _sheetStatBox(
                        label: language.text(hi: 'सटीकता', en: 'Accuracy'),
                        value: '${entry.accuracy.toStringAsFixed(1)}%',
                        color: tk.success,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _sheetStatBox(
                        label: language.text(hi: 'कुल टेस्ट', en: 'Tests Given'),
                        value: '${entry.testsCount}',
                        color: orange,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _sheetStatBox(
                        label: language.text(hi: 'सही उत्तर', en: 'Correct Qs'),
                        value:
                            '${entry.correctAnswers} / ${entry.attemptedQuestions}',
                        color: tk.info,
                      ),
                    ),
                  ],
                ),
                if (entry.isCurrentUser) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const PerformanceAnalyticsScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.insights_rounded, size: 18),
                      label: Text(
                        language.text(
                          hi: 'अपनी विस्तृत Performance रिपोर्ट देखें',
                          en: 'View Your Full Performance Analytics',
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _sheetStatBox({
    required String label,
    required String value,
    required Color color,
  }) {
    final tk = context.tk;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: tk.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tk.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 16.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: tk.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(LanguageService language) {
    final tk = context.tk;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.emoji_events_outlined, size: 58, color: tk.textMuted),
          const SizedBox(height: 12),
          Text(
            language.text(
              hi: 'इस समयावधि में अभी कोई रैंकिंग उपलब्ध नहीं है',
              en: 'No rankings available for this period yet',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: navy,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            language.text(
              hi: 'पहला टेस्ट सबमिट करें और लीडरबोर्ड पर #1 स्थान प्राप्त करें!',
              en: 'Submit a test now and claim the #1 spot on the leaderboard!',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: tk.textSecondary, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(LanguageService language) {
    final tk = context.tk;
    return Padding(
      padding: const EdgeInsets.all(26),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.cloud_off_rounded, size: 50, color: tk.textMuted),
          const SizedBox(height: 12),
          Text(
            language.text(
              hi: 'लीडरबोर्ड लोड नहीं हो सका',
              en: 'Could not load leaderboard',
            ),
            style: TextStyle(
              color: navy,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            language.text(
              hi: 'कृपया इंटरनेट कनेक्शन जाँचें और दोबारा प्रयास करें।',
              en: 'Please check your internet connection and try again.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: tk.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadLeaderboard,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(language.text(hi: 'दोबारा प्रयास करें', en: 'Retry')),
          ),
        ],
      ),
    );
  }
}

class _LeaderboardEntry {
  final String userId;
  final String fullName;
  final int testsCount;
  final double obtainedMarks;
  final double totalMarks;
  final int correctAnswers;
  final int wrongAnswers;
  final int attemptedQuestions;
  final double accuracy;
  final double scorePercentage;
  final int timeTakenSeconds;
  final bool isCurrentUser;
  int rank;

  _LeaderboardEntry({
    required this.userId,
    required this.fullName,
    required this.testsCount,
    required this.obtainedMarks,
    required this.totalMarks,
    required this.correctAnswers,
    required this.wrongAnswers,
    required this.attemptedQuestions,
    required this.accuracy,
    required this.scorePercentage,
    required this.timeTakenSeconds,
    required this.isCurrentUser,
  }) : rank = 0;

  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'TK';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory _LeaderboardEntry.fromMap(
    Map<String, dynamic> map, {
    required String currentUserId,
  }) {
    final uid = (map['user_id'] ?? '').toString();
    final obtained = (map['obtained_marks'] as num?)?.toDouble() ?? 0.0;
    final total = (map['total_marks'] as num?)?.toDouble() ?? 0.0;
    final attempted = (map['attempted_questions'] as num?)?.toInt() ?? 0;
    final correct = (map['correct_answers'] as num?)?.toInt() ?? 0;
    final wrong = (map['wrong_answers'] as num?)?.toInt() ?? 0;
    final acc = (map['accuracy'] as num?)?.toDouble() ??
        (attempted > 0 ? (correct / attempted) * 100.0 : 0.0);
    final pct = total > 0 ? (obtained / total) * 100.0 : 0.0;
    final name = (map['full_name'] ?? '').toString().trim();

    return _LeaderboardEntry(
      userId: uid,
      fullName: name.isNotEmpty
          ? name
          : (uid == currentUserId
              ? 'You'
              : 'Aspirant #${uid.substring(0, uid.length >= 4 ? 4 : uid.length).toUpperCase()}'),
      testsCount: (map['tests_count'] as num?)?.toInt() ?? 1,
      obtainedMarks: obtained,
      totalMarks: total,
      correctAnswers: correct,
      wrongAnswers: wrong,
      attemptedQuestions: attempted,
      accuracy: acc,
      scorePercentage: pct,
      timeTakenSeconds: (map['time_taken_seconds'] as num?)?.toInt() ?? 0,
      isCurrentUser: uid == currentUserId,
    );
  }
}