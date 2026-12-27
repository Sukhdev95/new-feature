
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'testkosh_theme.dart';

import '../services/language_service.dart';
import 'test_instructions_screen.dart';

// My Tests Screen - सभी उपलब्ध Published Tests दिखाने के लिए
class MyTestsScreen extends StatefulWidget {
  const MyTestsScreen({super.key});

  @override
  State<MyTestsScreen> createState() => _MyTestsScreenState();
}

class _MyTestsScreenState extends State<MyTestsScreen> {
  // Supabase से Tests की List लाने वाला Future
  late Future<List<Map<String, dynamic>>> testsFuture;
  // Test Title और Exam Name से उपलब्ध Tests खोजें।
  String searchQuery = '';
  String statusFilter = 'all'; // all | unattempted | attempted
  String typeFilter = 'all'; // all | pyq | practice_test | topic_test | daily_quiz | current_affairs | mock_test
  String negativeFilter = 'all'; // all | no_negative | with_negative
  String sortBy = 'newest'; // newest | shortest | most_questions
  // Search Box के Text को Clear Button से भी नियंत्रित करें
  final TextEditingController searchController = TextEditingController();

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    testsFuture = loadTests();
  }

  String? _openChip = 'all'; // null = list बंद

  void _toggleChip(String key) {
    setState(() {
      _openChip = _openChip == key ? null : key;
      statusFilter = (_openChip == 'unattempted' || _openChip == 'attempted') ? _openChip! : 'all';
      typeFilter = (_openChip == 'pyq' || _openChip == 'practice_test' || _openChip == 'current_affairs') ? _openChip! : 'all';
    });
  }

  int get _activeFilterCount {
    int count = 0;
    if (statusFilter != 'all') count++;
    if (typeFilter != 'all') count++;
    if (negativeFilter != 'all') count++;
    if (sortBy != 'newest') count++;
    return count;
  }

  void _clearAllFilters() {
    searchController.clear();
    setState(() {
      searchQuery = '';
      _openChip = null;
      statusFilter = 'all';
      typeFilter = 'all';
      negativeFilter = 'all';
      sortBy = 'newest';
    });
  }

  // Supabase Database से सभी Published Tests और Student की Attempt स्थिति प्राप्त करें
  Future<List<Map<String, dynamic>>> loadTests() async {
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;

    final response = await supabase
        .from('tests')
        .select(
          'id, title, title_hi, title_en, description, duration_minutes, '
          'total_questions, total_marks, negative_marking, '
          'negative_marks, test_type, original_exam_name, '
          'original_exam_year, exam_shift, created_at',
        )
        .eq('is_published', true)
        .order('created_at', ascending: false);

    final attemptedIds = <String>{};
    if (user != null) {
      try {
        final attemptsResponse = await supabase
            .from('test_attempts')
            .select('test_id')
            .eq('user_id', user.id)
            .eq('status', 'submitted');
        for (final row in attemptsResponse as List) {
          final tid = row['test_id']?.toString();
          if (tid != null) attemptedIds.add(tid);
        }
      } catch (_) {
        // Attempt status लोड न हो पाने पर भी Tests सूची दिखाएँ
      }
    }

    // प्राप्त Data को List में बदलें
    return response.map<Map<String, dynamic>>((test) {
      final map = Map<String, dynamic>.from(test);
      map['is_attempted'] = attemptedIds.contains(map['id']?.toString());
      return map;
    }).toList();
  }

  // Tests को दोबारा Load करें
  Future<void> refreshTests() async {
    final nextFuture = loadTests();
    setState(() {
      testsFuture = nextFuture;
    });
    await nextFuture;
  }

  // Instructions Screen खोलने का Function; लौटने पर Attempt Status ताज़ा करें
  Future<void> openTestInstructions({
    required String testId,
    required String testTitle,
    required String examName,
    required String description,
    required int duration,
    required int totalQuestions,
    required int totalMarks,
    required bool negativeMarking,
    required double negativeMarks,
    String testTitleEnglish = '',
    String testType = '',
    List<String> originalExamLabels = const [],
  }) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TestInstructionsScreen(
          testId: testId,
          testTitle: testTitle,
          examName: examName,
          description: description,
          durationMinutes: duration,
          totalQuestions: totalQuestions,
          totalMarks: totalMarks,
          negativeMarking: negativeMarking,
          negativeMarks: negativeMarks,
          testTitleEnglish: testTitleEnglish,
          testType: testType,
          originalExamLabels: originalExamLabels,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      testsFuture = loadTests();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: testsFuture,
      builder: (context, snapshot) {
        // Data आने तक Loading Indicator दिखाएँ
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        // Database Error आने पर Retry विकल्प दिखाएँ
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline,
                    color: this.context.tk.error,
                    size: 45,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Tests लोड नहीं हो सके।',
                    style: TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'कृपया इंटरनेट कनेक्शन जाँचें और दोबारा प्रयास करें।\nPlease check your internet connection and try again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12, color: this.context.tk.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: refreshTests,
                    icon: Icon(Icons.refresh),
                    label: Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        final tests = snapshot.data ?? [];

        // कोई Published Test उपलब्ध नहीं है
        if (tests.isEmpty) {
          return RefreshIndicator(
            onRefresh: refreshTests,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(height: 150),
                Icon(
                  Icons.assignment_outlined,
                  size: 60,
                  color: this.context.tk.textMuted,
                ),
                SizedBox(height: 15),
                Center(
                  child: Text('अभी कोई Mock Test उपलब्ध नहीं है।'),
                ),
              ],
            ),
          );
        }

        // Search और सभी Active Filters के अनुसार Tests Filter व Sort करें।
        final language = LanguageService.of(context);
        final query = searchQuery.trim().toLowerCase();
        final filteredTests = tests.where((test) {
          final examName = test['original_exam_name']?.toString() ?? '';
          final searchableText =
              "${test['title'] ?? ''} ${test['title_hi'] ?? ''} ${test['title_en'] ?? ''} $examName ${test['original_exam_year'] ?? ''}".toLowerCase();
          if (query.isNotEmpty && !searchableText.contains(query)) return false;

          final isAttempted = test['is_attempted'] == true;
          if (statusFilter == 'attempted' && !isAttempted) return false;
          if (statusFilter == 'unattempted' && isAttempted) return false;

          final tType = (test['test_type'] ?? '').toString().toLowerCase();
          if (typeFilter != 'all') {
            if (typeFilter == 'practice_test') {
              if (tType != 'practice_test' && tType != 'practice' && tType != 'mixed_test') {
                return false;
              }
            } else if (typeFilter == 'mock_test') {
              if (tType != 'mock_test' && tType != 'mock' && tType != 'full_mock') {
                return false;
              }
            } else if (tType != typeFilter) {
              return false;
            }
          }

          final hasNegative = test['negative_marking'] == true;
          if (negativeFilter == 'no_negative' && hasNegative) return false;
          if (negativeFilter == 'with_negative' && !hasNegative) return false;

          return true;
        }).toList();

        if (sortBy == 'shortest') {
          filteredTests.sort((a, b) =>
              ((a['duration_minutes'] as num?)?.toInt() ?? 0)
                  .compareTo((b['duration_minutes'] as num?)?.toInt() ?? 0));
        } else if (sortBy == 'most_questions') {
          filteredTests.sort((a, b) =>
              ((b['total_questions'] as num?)?.toInt() ?? 0)
                  .compareTo((a['total_questions'] as num?)?.toInt() ?? 0));
        }

        // सभी Published Tests की Searchable और Filterable List दिखाएँ
        return RefreshIndicator(
          onRefresh: refreshTests,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Navy Gradient Header: My Tests Screen का मुख्य परिचय
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [this.context.tk.primary, this.context.tk.primary],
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
                              hi: 'अपनी तैयारी को परखें',
                              en: 'Test Your Preparation',
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            language.text(
                              hi: '${tests.length} प्रकाशित टेस्ट उपलब्ध हैं',
                              en: '${tests.length} published tests available',
                            ),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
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
                        Icons.assignment_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // उपलब्ध और Filter किए गए Tests की संख्या
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  color: this.context.tk.surface,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: this.context.tk.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.library_books_rounded,
                      color: this.context.tk.accent,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        language.text(
                          hi: 'उपलब्ध मॉक टेस्ट',
                          en: 'Available Mock Tests',
                        ),
                        style: TextStyle(
                          color: this.context.tk.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${filteredTests.length} / ${tests.length}',
                      style: TextStyle(
                        color: this.context.tk.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: searchController,
                      onChanged: (value) => setState(() => searchQuery = value),
                      decoration: InputDecoration(
                        hintText: language.text(
                          hi: 'Test, Exam या वर्ष खोजें...',
                          en: 'Search test, exam or year...',
                        ),
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: searchQuery.isEmpty
                            ? null
                            : IconButton(
                                tooltip: language.text(hi: 'साफ करें', en: 'Clear'),
                                onPressed: () {
                                  searchController.clear();
                                  setState(() => searchQuery = '');
                                },
                                icon: const Icon(Icons.close),
                              ),
                        filled: true,
                        fillColor: this.context.tk.surface,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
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
                    _quickFilterChip(
                      label: language.text(hi: 'सभी', en: 'All'),
                      selected: statusFilter == 'all',
                      onTap: () => setState(() => statusFilter = 'all'),
                    ),
                    const SizedBox(width: 7),
                    _quickFilterChip(
                      label: language.text(hi: 'नए (Unattempted)', en: 'Unattempted'),
                      selected: statusFilter == 'unattempted',
                      onTap: () => setState(() => statusFilter = 'unattempted'),
                    ),
                    const SizedBox(width: 7),
                    _quickFilterChip(
                      label: language.text(hi: 'दिए हुए (Attempted)', en: 'Attempted'),
                      selected: statusFilter == 'attempted',
                      onTap: () => setState(() => statusFilter = 'attempted'),
                    ),
                    const SizedBox(width: 7),
                    _quickFilterChip(
                      label: language.text(hi: 'PYQ', en: 'PYQ'),
                      selected: typeFilter == 'pyq',
                      onTap: () => setState(() =>
                          typeFilter = typeFilter == 'pyq' ? 'all' : 'pyq'),
                    ),
                    const SizedBox(width: 7),
                    _quickFilterChip(
                      label: language.text(hi: 'Practice', en: 'Practice'),
                      selected: typeFilter == 'practice_test',
                      onTap: () => setState(() => typeFilter =
                          typeFilter == 'practice_test' ? 'all' : 'practice_test'),
                    ),
                    const SizedBox(width: 7),
                                        for (final chip in [
                      ('all', language.text(hi: 'सभी', en: 'All')),
                      ('unattempted', language.text(hi: 'नए (Unattempted)', en: 'Unattempted')),
                      ('attempted', language.text(hi: 'दिए हुए (Attempted)', en: 'Attempted')),
                      ('pyq', 'PYQ'),
                      ('practice_test', 'Practice'),
                      ('current_affairs', 'Current Affairs'),
                    ]) ...[
                      _quickFilterChip(
                        label: chip.$2,
                        selected: _openChip == chip.$1,
                        onTap: () => _toggleChip(chip.$1),
                      ),
                      const SizedBox(width: 7),
                    ],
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
              const SizedBox(height: 14),
              if (_openChip == null && searchQuery.isEmpty && _activeFilterCount == 0)
                const SizedBox.shrink()
              else if (filteredTests.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(
                        language.text(
                          hi: 'चुने गए फ़िल्टर से कोई Test नहीं मिला।',
                          en: 'No tests match the selected filters.',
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
                ),
              // प्रत्येक Filtered Test का Card बनाएँ
              if (_openChip != null || searchQuery.isNotEmpty || _activeFilterCount > 0)
                ...filteredTests.map((test) => testCard(test)),
            ],
          ),
        );
      },
    );
  }

  Widget _quickFilterChip({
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
    String tempStatus = statusFilter;
    String tempType = typeFilter;
    String tempNegative = negativeFilter;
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
                                hi: 'टेस्ट फ़िल्टर और क्रम',
                                en: 'Filter & Sort Tests',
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
                                tempStatus = 'all';
                                tempType = 'all';
                                tempNegative = 'all';
                                tempSort = 'newest';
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
                        language.text(hi: 'स्थिति (Status)', en: 'Attempt Status'),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          sheetChip(language.text(hi: 'सभी', en: 'All'),
                              tempStatus == 'all',
                              () => setSheetState(() => tempStatus = 'all')),
                          sheetChip(language.text(hi: 'नए (Unattempted)', en: 'Unattempted'),
                              tempStatus == 'unattempted',
                              () => setSheetState(() => tempStatus = 'unattempted')),
                          sheetChip(language.text(hi: 'दिए हुए (Attempted)', en: 'Attempted'),
                              tempStatus == 'attempted',
                              () => setSheetState(() => tempStatus = 'attempted')),
                        ],
                      ),
                      const SizedBox(height: 14),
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
                          sheetChip(language.text(hi: 'Practice', en: 'Practice'),
                              tempType == 'practice_test',
                              () => setSheetState(() => tempType = 'practice_test')),
                          sheetChip(language.text(hi: 'Topic Test', en: 'Topic Test'),
                              tempType == 'topic_test',
                              () => setSheetState(() => tempType = 'topic_test')),
                          sheetChip(language.text(hi: 'Daily Quiz', en: 'Daily Quiz'),
                              tempType == 'daily_quiz',
                              () => setSheetState(() => tempType = 'daily_quiz')),
                          sheetChip(language.text(hi: 'Current Affairs', en: 'Current Affairs'),
                              tempType == 'current_affairs',
                              () => setSheetState(() => tempType = 'current_affairs')),
                          sheetChip(language.text(hi: 'Mock Test', en: 'Mock Test'),
                              tempType == 'mock_test',
                              () => setSheetState(() => tempType = 'mock_test')),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        language.text(hi: 'नेगेटिव मार्किंग', en: 'Negative Marking'),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          sheetChip(language.text(hi: 'सभी', en: 'All'),
                              tempNegative == 'all',
                              () => setSheetState(() => tempNegative = 'all')),
                          sheetChip(language.text(hi: 'बिना नेगेटिव', en: 'No Negative'),
                              tempNegative == 'no_negative',
                              () => setSheetState(() => tempNegative = 'no_negative')),
                          sheetChip(language.text(hi: 'नेगेटिव मार्किंग सहित', en: 'With Negative'),
                              tempNegative == 'with_negative',
                              () => setSheetState(() => tempNegative = 'with_negative')),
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
                          sheetChip(language.text(hi: 'नवीनतम पहले', en: 'Newest First'),
                              tempSort == 'newest',
                              () => setSheetState(() => tempSort = 'newest')),
                          sheetChip(language.text(hi: 'सबसे छोटा समय', en: 'Shortest Time'),
                              tempSort == 'shortest',
                              () => setSheetState(() => tempSort = 'shortest')),
                          sheetChip(language.text(hi: 'सबसे अधिक प्रश्न', en: 'Most Questions'),
                              tempSort == 'most_questions',
                              () => setSheetState(() => tempSort = 'most_questions')),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() {
                              statusFilter = tempStatus;
                              typeFilter = tempType;
                              negativeFilter = tempNegative;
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

  // प्रत्येक Mock Test का Card
  Widget testCard(Map<String, dynamic> test) {
    // PYQ metadata में Exam Name हो तो दिखाएँ; अन्यथा सामान्य नाम रखें।
    final examName = (test['original_exam_name']?.toString().trim().isNotEmpty == true)
        ? test['original_exam_name'].toString()
        : 'Rajasthan Exam';

    final testId = test['id'].toString();
    final testTitle = (test['title_hi']?.toString().trim().isNotEmpty == true
            ? test['title_hi'].toString()
            : test['title']?.toString()) ??
        'Mock Test';
    final testTitleEnglish = test['title_en']?.toString() ?? '';
    final description = test['description']?.toString() ?? '';
    final originalExamLabels = <String>[
      if ((test['original_exam_name']?.toString() ?? '').trim().isNotEmpty)
        'Exam: ${test['original_exam_name']}',
      if (test['original_exam_year'] != null)
        'Year: ${test['original_exam_year']}',
      if ((test['exam_shift']?.toString() ?? '').trim().isNotEmpty)
        'Shift: ${test['exam_shift']}',
    ];

    // Database से Numeric Values प्राप्त करें
    final duration = (test['duration_minutes'] as num?)?.toInt() ?? 60;
    final questions = (test['total_questions'] as num?)?.toInt() ?? 0;
    final marks = (test['total_marks'] as num?)?.toDouble() ?? 0;

    final negativeMarking = test['negative_marking'] == true;
    final negativeMarks =
        (test['negative_marks'] as num?)?.toDouble() ?? 0;

    // Test Card दबाने पर Instructions खोलें
    void openInstructions() {
      openTestInstructions(
        testId: testId,
        testTitle: testTitle,
        examName: examName,
        description: description,
        duration: duration,
        totalQuestions: questions,
        totalMarks: marks.toInt(),
        negativeMarking: negativeMarking,
        negativeMarks: negativeMarks,
        testTitleEnglish: testTitleEnglish,
        testType: test['test_type']?.toString() ?? '',
        originalExamLabels: originalExamLabels,
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: context.tk.border),
        boxShadow: [
          BoxShadow(
            color: context.tk.primary.withValues(alpha: 0.045),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(19),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: openInstructions,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Exam का नाम
                Row(
                  children: [
                    Icon(
                      Icons.school_rounded,
                      size: 18,
                      color: context.tk.primary,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        examName,
                        style: TextStyle(
                          color: context.tk.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 15,
                      color: context.tk.textMuted,
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Test का Title
                Text(
                  testTitle,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: context.tk.textPrimary,
                  ),
                ),

                if (testTitleEnglish.trim().isNotEmpty && testTitleEnglish != testTitle) ...[
                  const SizedBox(height: 3),
                  Text(testTitleEnglish, style: TextStyle(color: context.tk.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
                ],

                // उपलब्ध मूल परीक्षा की जानकारी दिखाएँ।
                if (originalExamLabels.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(originalExamLabels.join('  •  '), style: TextStyle(color: context.tk.primary, fontSize: 11, fontWeight: FontWeight.w600)),
                ],

                // Test का Description
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.tk.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],

                const SizedBox(height: 15),

                // Questions, Duration और Marks की जानकारी
                Wrap(
                  spacing: 18,
                  runSpacing: 10,
                  children: [
                    _testInfo(
                      Icons.help_outline_rounded,
                      '$questions Questions',
                    ),
                    _testInfo(
                      Icons.timer_outlined,
                      '$duration Minutes',
                    ),
                    _testInfo(
                      Icons.star_outline_rounded,
                      '$marks Marks',
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Negative Marking की जानकारी
                if (negativeMarking)
                  Text(
                    'Negative Marking: -$negativeMarks',
                    style: TextStyle(
                      color: context.tk.error,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else
                  Text(
                    'No Negative Marking',
                    style: TextStyle(
                      color: context.tk.success,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                const SizedBox(height: 14),

                // Instructions खोलने का बटन
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: openInstructions,
                    icon: Icon(Icons.play_arrow_rounded),
                    label: Text('Start Test'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.tk.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Test की छोटी जानकारी दिखाने वाला Widget
  Widget _testInfo(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: context.tk.background,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: context.tk.textSecondary),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: context.tk.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}