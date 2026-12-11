import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'testkosh_theme.dart';

import '../services/language_service.dart';
import 'answer_review_screen.dart';
import 'result_screen.dart';

// Student के सभी Submitted Attempts की History
class MyResultsScreen extends StatefulWidget {
  final bool showAppBar;

  const MyResultsScreen({super.key, this.showAppBar = true});

  @override
  State<MyResultsScreen> createState() => _MyResultsScreenState();
}

class _MyResultsScreenState extends State<MyResultsScreen> {
  late Future<List<Map<String, dynamic>>> resultsFuture;
  // पुराने Results में Test या Exam के नाम से Search करें।
  String searchQuery = '';
  String typeFilter = 'all'; // all | pyq | practice_test | daily_quiz | current_affairs | mock_test
  String dateFilter = 'all'; // all | week | month
  String scoreFilter = 'all'; // all | high | medium | low
  String sortBy = 'latest'; // latest | highest_score | highest_accuracy
  // Search Field के Text को Clear Button से नियंत्रित करें
  final TextEditingController searchController = TextEditingController();

  int get _activeFilterCount {
    int count = 0;
    if (typeFilter != 'all') count++;
    if (dateFilter != 'all') count++;
    if (scoreFilter != 'all') count++;
    if (sortBy != 'latest') count++;
    return count;
  }

  void _clearAllFilters() {
    searchController.clear();
    setState(() {
      searchQuery = '';
      typeFilter = 'all';
      dateFilter = 'all';
      scoreFilter = 'all';
      sortBy = 'latest';
    });
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    resultsFuture = loadResults();
  }

  // Login किए हुए Student के Attempts और संबंधित Exam/Test जानकारी लाएँ
  Future<List<Map<String, dynamic>>> loadResults() async {
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw Exception('कृपया दोबारा Login करें।');
    }

    final response = await supabase
        .from('test_attempts')
        .select(
          'id, user_id, test_id, started_at, submitted_at, created_at, '
          'total_questions, attempted_questions, correct_answers, '
          'wrong_answers, unanswered_questions, obtained_marks, '
          'total_marks, time_taken_seconds, status',
        )
        .eq('user_id', user.id)
        .eq('status', 'submitted')
        // पहले Latest Submission, फिर Created Time के आधार पर क्रम
        .order('submitted_at', ascending: false)
        .order('created_at', ascending: false);

    final attempts = (response as List)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();

    if (attempts.isEmpty) return [];

    // संबंधित Test IDs प्राप्त करें
    final testIds = attempts
        .map((item) => item['test_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList();

    final Map<String, Map<String, dynamic>> testMap = {};
    if (testIds.isNotEmpty) {
      // मौजूदा subject-based schema में tests.exam_id उपलब्ध नहीं है।
      // इसलिए केवल Test के मौजूद bilingual title और optional PYQ metadata लें।
      final testResponse = await supabase
          .from('tests')
          .select('id, title, title_hi, title_en, test_type, original_exam_name')
          .inFilter('id', testIds);

      for (final item in testResponse as List) {
        final test = Map<String, dynamic>.from(item as Map);
        testMap[test['id'] as String] = test;
      }
    }

    // प्रत्येक Test के कुल Attempts गिनें
    final Map<String, int> totalAttemptsByTest = {};
    for (final attempt in attempts) {
      final testId = attempt['test_id'] as String?;
      if (testId != null) {
        totalAttemptsByTest[testId] = (totalAttemptsByTest[testId] ?? 0) + 1;
      }
    }

    // Query नवीनतम पहले है; इसलिए पुराने Attempt को छोटा Number मिलेगा
    final Map<String, int> seenAttemptsByTest = {};

    return attempts.map((attempt) {
      final testId = attempt['test_id'] as String?;
      final test = testId == null ? null : testMap[testId];
      final examName = test?['original_exam_name'] as String? ?? '';

      int attemptNumber = 1;
      if (testId != null) {
        final seen = (seenAttemptsByTest[testId] ?? 0) + 1;
        seenAttemptsByTest[testId] = seen;
        attemptNumber = (totalAttemptsByTest[testId] ?? 1) - seen + 1;
      }

      return {
        ...attempt,
        'test_title': test?['title'] ?? test?['title_hi'] ?? test?['title_en'] ?? 'Test',
        'test_title_hi': test?['title_hi'] ?? test?['title'] ?? test?['title_en'] ?? 'Test',
        'test_title_en': test?['title_en'] ?? test?['title'] ?? test?['title_hi'] ?? 'Test',
        'test_type': test?['test_type']?.toString() ?? '',
        'exam_name': examName,
        'attempt_number': attemptNumber,
      };
    }).toList();
  }

  int _toInt(dynamic value) => (value as num?)?.toInt() ?? 0;

  double _toDouble(dynamic value) => (value as num?)?.toDouble() ?? 0.0;

  String _formatDate(dynamic value) {
    if (value == null) return '—';

    final date = DateTime.tryParse(value.toString())?.toLocal();
    if (date == null) return '—';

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

    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '${date.day} ${months[date.month - 1]} ${date.year}  $hour:$minute';
  }

  String _formatDuration(dynamic value) {
    final seconds = _toInt(value);
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainingSeconds = seconds % 60;

    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m ${remainingSeconds}s';
    return '${remainingSeconds}s';
  }

  Future<void> _refresh() async {
    final future = loadResults();
    setState(() => resultsFuture = future);
    await future;
  }

  @override
  Widget build(BuildContext context) {
    final appLanguage = LanguageService.of(context);
    return Scaffold(
      appBar: widget.showAppBar
          ? AppBar(
              title: Text(
                appLanguage.text(hi: 'मेरे परिणाम', en: 'My Results'),
              ),
              actions: [
                IconButton(
                  tooltip: appLanguage.text(hi: 'रीफ्रेश करें', en: 'Refresh'),
                  onPressed: () {
                    setState(() => resultsFuture = loadResults());
                  },
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            )
          : null,
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: resultsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _errorView(
              'परिणाम लोड नहीं हो सके। कृपया Internet Connection जाँचकर पुनः प्रयास करें। / Could not load results. Please check your connection and retry.',
            );
          }

          final results = snapshot.data ?? [];

          if (results.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(height: 150),
                  Icon(Icons.assignment_outlined, size: 60, color: this.context.tk.textMuted),
                  SizedBox(height: 15),
                  Center(
                    child: Text(
                      'अभी कोई Test Result नहीं है।\n'
                      'No test attempts available yet.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            );
          }

          // Search, Test Type, Date Range, Score Tier और Sort लागू करें।
          final language = LanguageService.of(context);
          final now = DateTime.now();
          final query = searchQuery.trim().toLowerCase();
          final filteredResults = results.where((item) {
            final searchableText =
                "${item['test_title'] ?? ''} ${item['test_title_hi'] ?? ''} ${item['test_title_en'] ?? ''} ${item['exam_name'] ?? ''}"
                    .toLowerCase();
            if (query.isNotEmpty && !searchableText.contains(query)) {
              return false;
            }

            if (typeFilter != 'all') {
              final tType = (item['test_type'] ?? '').toString().toLowerCase();
              if (typeFilter == 'practice_test') {
                if (tType != 'practice_test' &&
                    tType != 'practice' &&
                    tType != 'mixed_test' &&
                    tType != 'topic_test') {
                  return false;
                }
              } else if (typeFilter == 'mock_test') {
                if (tType != 'mock_test' &&
                    tType != 'mock' &&
                    tType != 'full_mock') {
                  return false;
                }
              } else if (tType != typeFilter) {
                return false;
              }
            }

            if (dateFilter != 'all') {
              final dt = DateTime.tryParse(
                (item['submitted_at'] ?? item['started_at'] ?? item['created_at'] ?? '')
                    .toString(),
              )?.toLocal();
              if (dt == null) return false;
              final days = now.difference(dt).inDays;
              if (dateFilter == 'week' && days > 7) return false;
              if (dateFilter == 'month' && days > 30) return false;
            }

            if (scoreFilter != 'all') {
              final obtained = _toDouble(item['obtained_marks']);
              final total = _toDouble(item['total_marks']);
              final pct = total > 0 ? (obtained / total) * 100 : 0.0;
              if (scoreFilter == 'high' && pct < 75) return false;
              if (scoreFilter == 'medium' && (pct < 50 || pct >= 75)) {
                return false;
              }
              if (scoreFilter == 'low' && pct >= 50) return false;
            }

            return true;
          }).toList();

          if (sortBy == 'highest_score') {
            filteredResults.sort((a, b) {
              final totalA = _toDouble(a['total_marks']);
              final totalB = _toDouble(b['total_marks']);
              final pctA = totalA > 0 ? _toDouble(a['obtained_marks']) / totalA : 0.0;
              final pctB = totalB > 0 ? _toDouble(b['obtained_marks']) / totalB : 0.0;
              return pctB.compareTo(pctA);
            });
          } else if (sortBy == 'highest_accuracy') {
            filteredResults.sort((a, b) {
              final attA = _toInt(a['attempted_questions']);
              final attB = _toInt(b['attempted_questions']);
              final accA = attA > 0 ? _toInt(a['correct_answers']) / attA : 0.0;
              final accB = attB > 0 ? _toInt(b['correct_answers']) / attB : 0.0;
              return accB.compareTo(accA);
            });
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(14),
              itemCount: filteredResults.isEmpty ? 3 : filteredResults.length + 2,
              itemBuilder: (context, index) {
                if (index == 0) {
                  // Results Screen का नया Header और Attempts Summary
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                this.context.tk.primary,
                                this.context.tk.primary,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      language.text(
                                        hi: 'आपकी मेहनत का परिणाम',
                                        en: 'Your Performance Summary',
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      language.text(
                                        hi: 'अपना टेस्ट प्रदर्शन देखें और सुधार करें',
                                        en: 'Review your test results and keep improving',
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(height: 7),
                                    Text(
                                      language.text(
                                        hi: '${results.length} सबमिट किए गए प्रयास',
                                        en: '${results.length} Submitted Attempts',
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: const Icon(
                                  Icons.analytics_rounded,
                                  color: Colors.white,
                                  size: 24,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          decoration: BoxDecoration(
                            color: context.tk.surface,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: this.context.tk.border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.history_rounded,
                                color: this.context.tk.accent,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  language.text(
                                    hi: 'टेस्ट प्रयास इतिहास',
                                    en: 'Test Attempt History',
                                  ),
                                  style: TextStyle(
                                    color: this.context.tk.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '${filteredResults.length} / ${results.length}',
                                style: TextStyle(
                                  color: this.context.tk.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }

                if (index == 1) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: searchController,
                                onChanged: (value) =>
                                    setState(() => searchQuery = value),
                                decoration: InputDecoration(
                                  hintText: language.text(
                                    hi: 'Test या Exam खोजें...',
                                    en: 'Search test or exam...',
                                  ),
                                  prefixIcon: const Icon(Icons.search),
                                  suffixIcon: searchQuery.isEmpty
                                      ? null
                                      : IconButton(
                                          tooltip: language.text(
                                              hi: 'साफ करें', en: 'Clear'),
                                          onPressed: () {
                                            searchController.clear();
                                            setState(() => searchQuery = '');
                                          },
                                          icon: const Icon(Icons.close),
                                        ),
                                  filled: true,
                                  fillColor: this.context.tk.surface,
                                  contentPadding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: () => _openFilterSheet(language),
                              icon: const Icon(Icons.tune_rounded, size: 18),
                              label: Text(
                                _activeFilterCount == 0
                                    ? language.text(hi: 'फ़िल्टर', en: 'Filters')
                                    : '${language.text(hi: 'फ़िल्टर', en: 'Filters')} ($_activeFilterCount)',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _activeFilterCount > 0
                                    ? Colors.white
                                    : this.context.tk.primary,
                                backgroundColor: _activeFilterCount > 0
                                    ? this.context.tk.primary
                                    : this.context.tk.surface,
                                side: BorderSide(color: this.context.tk.primary),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _resultChip(
                                label: language.text(hi: 'पिछले 7 दिन', en: 'Last 7 Days'),
                                selected: dateFilter == 'week',
                                onTap: () => setState(() =>
                                    dateFilter = dateFilter == 'week' ? 'all' : 'week'),
                              ),
                              const SizedBox(width: 7),
                              _resultChip(
                                label: language.text(hi: 'पिछले 30 दिन', en: 'Last 30 Days'),
                                selected: dateFilter == 'month',
                                onTap: () => setState(() =>
                                    dateFilter = dateFilter == 'month' ? 'all' : 'month'),
                              ),
                              const SizedBox(width: 7),
                              _resultChip(
                                label: language.text(hi: 'बेहतरीन (≥75%)', en: 'Top (≥75%)'),
                                selected: scoreFilter == 'high',
                                onTap: () => setState(() =>
                                    scoreFilter = scoreFilter == 'high' ? 'all' : 'high'),
                              ),
                              const SizedBox(width: 7),
                              _resultChip(
                                label: language.text(hi: 'सुधार ज़रूरी (<50%)', en: 'Needs Work (<50%)'),
                                selected: scoreFilter == 'low',
                                onTap: () => setState(() =>
                                    scoreFilter = scoreFilter == 'low' ? 'all' : 'low'),
                              ),
                              if (_activeFilterCount > 0 || searchQuery.isNotEmpty) ...[
                                const SizedBox(width: 7),
                                ActionChip(
                                  avatar: Icon(Icons.clear_all_rounded,
                                      size: 16, color: this.context.tk.error),
                                  label: Text(
                                    language.text(hi: 'साफ करें', en: 'Reset'),
                                    style: TextStyle(
                                      color: this.context.tk.error,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  onPressed: _clearAllFilters,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }

                if (filteredResults.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        Text(
                          language.text(
                            hi: 'चुने गए फ़िल्टर से कोई Result नहीं मिला।',
                            en: 'No results match the selected filters.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 10),
                        TextButton.icon(
                          onPressed: _clearAllFilters,
                          icon: const Icon(Icons.refresh_rounded, size: 17),
                          label: Text(
                            language.text(
                              hi: 'सभी फ़िल्टर हटाएँ',
                              en: 'Clear all filters',
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return _attemptCard(filteredResults[index - 2]);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _resultChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: context.tk.primarySoft,
      backgroundColor: context.tk.surface,
      side: BorderSide(
        color: selected ? context.tk.primary : context.tk.border,
      ),
      labelStyle: TextStyle(
        color: selected ? context.tk.primary : context.tk.textSecondary,
        fontSize: 12,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );
  }

  void _openFilterSheet(LanguageService language) {
    String tempType = typeFilter;
    String tempDate = dateFilter;
    String tempScore = scoreFilter;
    String tempSort = sortBy;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.tk.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            Widget sheetChip(String label, bool isSelected, VoidCallback onTap) {
              return ChoiceChip(
                label: Text(label),
                selected: isSelected,
                onSelected: (_) => onTap(),
                selectedColor: context.tk.primarySoft,
                labelStyle: TextStyle(
                  color: isSelected
                      ? context.tk.primary
                      : context.tk.textSecondary,
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              );
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              language.text(
                                hi: 'परिणाम फ़िल्टर और क्रम',
                                en: 'Filter & Sort Results',
                              ),
                              style: TextStyle(
                                color: context.tk.primary,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setSheetState(() {
                                tempType = 'all';
                                tempDate = 'all';
                                tempScore = 'all';
                                tempSort = 'latest';
                              });
                            },
                            child: Text(
                              language.text(hi: 'रीसेट करें', en: 'Reset'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        language.text(hi: 'टेस्ट का प्रकार', en: 'Test Type'),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          sheetChip(language.text(hi: 'सभी', en: 'All'),
                              tempType == 'all',
                              () => setSheetState(() => tempType = 'all')),
                          sheetChip('PYQ', tempType == 'pyq',
                              () => setSheetState(() => tempType = 'pyq')),
                          sheetChip('Practice', tempType == 'practice_test',
                              () => setSheetState(() => tempType = 'practice_test')),
                          sheetChip('Daily Quiz', tempType == 'daily_quiz',
                              () => setSheetState(() => tempType = 'daily_quiz')),
                          sheetChip('Current Affairs', tempType == 'current_affairs',
                              () => setSheetState(() => tempType = 'current_affairs')),
                          sheetChip('Mock Test', tempType == 'mock_test',
                              () => setSheetState(() => tempType = 'mock_test')),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        language.text(hi: 'समयावधि', en: 'Date Range'),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          sheetChip(language.text(hi: 'सभी समय', en: 'All Time'),
                              tempDate == 'all',
                              () => setSheetState(() => tempDate = 'all')),
                          sheetChip(language.text(hi: 'पिछले 7 दिन', en: 'Last 7 Days'),
                              tempDate == 'week',
                              () => setSheetState(() => tempDate = 'week')),
                          sheetChip(language.text(hi: 'पिछले 30 दिन', en: 'Last 30 Days'),
                              tempDate == 'month',
                              () => setSheetState(() => tempDate = 'month')),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        language.text(hi: 'प्रदर्शन स्तर', en: 'Performance Tier'),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          sheetChip(language.text(hi: 'सभी', en: 'All'),
                              tempScore == 'all',
                              () => setSheetState(() => tempScore = 'all')),
                          sheetChip(language.text(hi: 'बेहतरीन (≥75%)', en: 'High (≥75%)'),
                              tempScore == 'high',
                              () => setSheetState(() => tempScore = 'high')),
                          sheetChip(language.text(hi: 'मध्यम (50-74%)', en: 'Medium (50-74%)'),
                              tempScore == 'medium',
                              () => setSheetState(() => tempScore = 'medium')),
                          sheetChip(language.text(hi: 'सुधार ज़रूरी (<50%)', en: 'Needs Work (<50%)'),
                              tempScore == 'low',
                              () => setSheetState(() => tempScore = 'low')),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        language.text(hi: 'क्रम (Sort By)', en: 'Sort By'),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          sheetChip(language.text(hi: 'नवीनतम पहले', en: 'Latest First'),
                              tempSort == 'latest',
                              () => setSheetState(() => tempSort = 'latest')),
                          sheetChip(language.text(hi: 'सबसे अधिक स्कोर', en: 'Highest Score'),
                              tempSort == 'highest_score',
                              () => setSheetState(() => tempSort = 'highest_score')),
                          sheetChip(language.text(hi: 'सबसे अधिक सटीकता', en: 'Highest Accuracy'),
                              tempSort == 'highest_accuracy',
                              () => setSheetState(() => tempSort = 'highest_accuracy')),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() {
                              typeFilter = tempType;
                              dateFilter = tempDate;
                              scoreFilter = tempScore;
                              sortBy = tempSort;
                            });
                            Navigator.pop(sheetContext);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: context.tk.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            language.text(hi: 'फ़िल्टर लागू करें', en: 'Apply Filters'),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _attemptCard(Map<String, dynamic> item) {
    final obtained = _toDouble(item['obtained_marks']);
    final total = _toDouble(item['total_marks']);
    final attempted = _toInt(item['attempted_questions']);
    final correct = _toInt(item['correct_answers']);
    final wrong = _toInt(item['wrong_answers']);
    final skipped = _toInt(item['unanswered_questions']);

    // Accuracy केवल Attempt किए गए Questions पर आधारित है
    final accuracy = attempted == 0 ? 0.0 : correct / attempted * 100;

    final date = _formatDate(
      item['submitted_at'] ?? item['started_at'] ?? item['created_at'],
    );

    final language = LanguageService.of(context);
    final testTitle = language.isHindi
        ? (item['test_title_hi'] as String? ??
            item['test_title'] as String? ??
            'Test')
        : (item['test_title_en'] as String? ??
            item['test_title'] as String? ??
            'Test');
    final examName = item['exam_name'] as String? ?? '';
    final attemptNumber = _toInt(item['attempt_number']);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(19),
        side: BorderSide(color: context.tk.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: context.tk.primarySoft,
                  child: Icon(
                    Icons.assignment_turned_in_rounded,
                    color: context.tk.primary,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        testTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: context.tk.primary,
                        ),
                      ),
                      if (examName.isNotEmpty)
                        Text(
                          examName,
                          style: TextStyle(
                            color: context.tk.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  'Attempt #$attemptNumber',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: context.tk.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              date,
              style: TextStyle(fontSize: 12, color: context.tk.textSecondary),
            ),
            Divider(height: 22),
            Row(
              children: [
                Expanded(
                  child: _stat(
                    'Score',
                    '${obtained.toStringAsFixed(2)} / ${total.toStringAsFixed(2)}',
                  ),
                ),
                Expanded(
                  child: _stat('Accuracy', '${accuracy.toStringAsFixed(1)}%'),
                ),
              ],
            ),
            const SizedBox(height: 13),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _smallStat('सही', 'Correct', correct, context.tk.success),
                _smallStat('गलत', 'Wrong', wrong, context.tk.error),
                _smallStat('छोड़े', 'Skipped', skipped, context.tk.textMuted),
                _smallStat(
                  'हल किए',
                  'Attempted',
                  attempted,
                  context.tk.primary,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.timer_outlined,
                  size: 16,
                  color: context.tk.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  _formatDuration(item['time_taken_seconds']),
                  style: TextStyle(fontSize: 12, color: context.tk.textSecondary),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AnswerReviewScreen(
                          attemptId: item['id'] as String,
                          testTitle: testTitle,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.fact_check_outlined, size: 17),
                  label: Text(
                    language.text(hi: 'उत्तर देखें', en: 'Review'),
                  ),
                ),
                const SizedBox(width: 4),
                TextButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ResultScreen(
                          attemptId: item['id'] as String,
                          testTitle: testTitle,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.visibility_outlined, size: 17),
                  label: Text(
                    language.text(hi: 'परिणाम', en: 'Result'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: context.tk.textSecondary),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: context.tk.primary,
          ),
        ),
      ],
    );
  }

  Widget _smallStat(String hindi, String english, int value, Color color) {
    return Column(
      children: [
        Text(
          '$value',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: color,
          ),
        ),
        Text(
          hindi,
          style: TextStyle(fontSize: 10, color: context.tk.textSecondary),
        ),
        Text(
          english,
          style: TextStyle(fontSize: 9, color: context.tk.textMuted),
        ),
      ],
    );
  }

  Widget _errorView(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 48, color: context.tk.textMuted),
            const SizedBox(height: 12),
            Text(
              'Results लोड नहीं हो सके।\nCould not load results.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              error,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: context.tk.error),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () {
                setState(() => resultsFuture = loadResults());
              },
              icon: Icon(Icons.refresh),
              label: Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}