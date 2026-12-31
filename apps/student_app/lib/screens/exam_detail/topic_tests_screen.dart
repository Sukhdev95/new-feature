part of '../exam_detail_screen.dart';

class TopicTestsScreen extends StatefulWidget {
  final String subjectId;
  final List<String> subjectIds;
  final String subjectName;
  final String topicId;
  final List<String> topicIds;
  final String topicName;

  const TopicTestsScreen({
    super.key,
    required this.subjectId,
    this.subjectIds = const [],
    required this.subjectName,
    required this.topicId,
    this.topicIds = const [],
    required this.topicName,
  });

  List<String> get allSubjectIds =>
      subjectIds.isEmpty ? [subjectId] : subjectIds;
  List<String> get allTopicIds =>
      topicIds.isEmpty ? [topicId] : topicIds;

  @override
  State<TopicTestsScreen> createState() => _TopicTestsScreenState();
}

class _TopicTestsScreenState extends State<TopicTestsScreen> {
  final SupabaseClient supabase = Supabase.instance.client;

  late Future<List<Map<String, dynamic>>> testsFuture;

  // Student अपनी तैयारी के अनुसार PYQ, Practice या Mixed चुन सकता है।
  String selectedTestType = 'all';
  String selectedAttemptFilter = 'all';
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    testsFuture = loadTopicTests();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // चुने हुए Subject और Topic के सभी Published Tests खोजें।
  // Test को Exam ID से सीमित नहीं करते; उसका संबंध प्रश्नों के Subject/Topic से तय होगा।
  // नई PYQ Metadata columns न होने पर पुराने schema से fallback करें।
    Future<List<Map<String, dynamic>>> loadTopicTests() async {
    // 1. सीधे tests टेबल से इस Subject और Topic के Published Tests लाएँ
    final directResponse = await supabase
        .from('tests')
        .select(
          'id, title, title_hi, title_en, description, duration_minutes, '
          'total_questions, total_marks, negative_marking, '
          'negative_marks, price, test_type, original_exam_name, original_exam_year',
        )
        .inFilter('subject_id', widget.allSubjectIds)
        .inFilter('topic_id', widget.allTopicIds)
        .eq('is_published', true)
        .order('created_at', ascending: false);

    final Map<String, Map<String, dynamic>> testsById = {};
    for (final row in directResponse as List<dynamic>) {
      final test = Map<String, dynamic>.from(row as Map);
      testsById[test['id'].toString()] = test;
    }

    // 2. test_questions मैपिंग से भी ऐसे Published Tests जोड़ें जिनके प्रश्न इसी Topic के हों
    try {
      final topicQuestions = await supabase
          .from('questions')
          .select('id, question_origin, original_exam_name, original_exam_year')
          .inFilter('subject_id', widget.allSubjectIds)
          .inFilter('topic_id', widget.allTopicIds)
          .eq('is_active', true);

      final topicQuestionList = List<Map<String, dynamic>>.from(topicQuestions);
      final qIds = topicQuestionList.map((q) => q['id'].toString()).toList();

      if (qIds.isNotEmpty) {
        final mappings = await supabase
            .from('test_questions')
            .select('test_id, question_id')
            .inFilter('question_id', qIds);

        final mappedTestIds = (mappings as List<dynamic>)
            .map((m) => m['test_id']?.toString() ?? '')
            .where((id) => id.isNotEmpty && !testsById.containsKey(id))
            .toSet()
            .toList();

        if (mappedTestIds.isNotEmpty) {
          final extraTests = await supabase
              .from('tests')
              .select(
                'id, title, title_hi, title_en, description, duration_minutes, '
                'total_questions, total_marks, negative_marking, '
                'negative_marks, price, test_type, original_exam_name, original_exam_year',
              )
              .inFilter('id', mappedTestIds)
              .eq('is_published', true)
              .order('created_at', ascending: false);

          for (final row in extraTests as List<dynamic>) {
            final test = Map<String, dynamic>.from(row as Map);
            testsById[test['id'].toString()] = test;
          }
        }
      }
    } catch (_) {
      // Mapping fallback optional है; सीधे subject/topic tests फिर भी दिखेंगे।
    }

    final List<Map<String, dynamic>> matchingTests = testsById.values.map((test) {
      final examName = test['original_exam_name']?.toString().trim() ?? '';
      final examYear = test['original_exam_year']?.toString() ?? '';
      final labels = <String>[];
      if (examName.isNotEmpty) {
        labels.add(examYear.isEmpty ? examName : '$examName $examYear');
      }
      test['original_exam_labels'] = labels;
      return test;
    }).toList();

    // Logged-in user ke submitted attempts load karein taaki Attempted badge dikhe.
    final user = supabase.auth.currentUser;
    final attemptedIds = <String>{};
    if (user != null && matchingTests.isNotEmpty) {
      try {
        final attemptRows = await supabase
            .from('test_attempts')
            .select('test_id')
            .eq('user_id', user.id)
            .eq('status', 'submitted')
            .inFilter(
              'test_id',
              matchingTests.map((t) => t['id'].toString()).toList(),
            );
        for (final row in attemptRows as List<dynamic>) {
          final id = (row as Map)['test_id']?.toString();
          if (id != null && id.isNotEmpty) attemptedIds.add(id);
        }
      } catch (_) {
        // Attempt status optional hai; fail hone par bhi tests list dikhegi.
      }
    }

    for (final test in matchingTests) {
      test['is_attempted'] = attemptedIds.contains(test['id'].toString());
    }

    return matchingTests;
  }

  // हर Practice Type के साथ उपलब्ध Tests की संख्या दिखाएँ।
  int _countForType(List<Map<String, dynamic>> tests, String type) {
    if (type == 'all') return tests.length;
    return tests.where((test) =>
        (test['test_type']?.toString() ?? 'unclassified') == type).length;
  }

  Widget _buildTestTypeChip(List<Map<String, dynamic>> tests, String value, String label) {
    final selected = selectedTestType == value;
    final count = _countForType(tests, value);
    return FilterChip(
      label: Text('$label ($count)'),
      selected: selected,
      showCheckmark: false,
      selectedColor: context.tk.primarySoft,
      backgroundColor: context.tk.surface,
      side: BorderSide(
        color: selected ? context.tk.primary : context.tk.border,
      ),
      labelStyle: TextStyle(
        color: selected ? context.tk.primary : context.tk.textSecondary,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      onSelected: (_) => setState(() => selectedTestType = value),
    );
  }

  String _testTypeLabel(dynamic value) {
    switch (value?.toString().toLowerCase()) {
      case 'pyq':
        return 'PREVIOUS YEAR';
      case 'practice':
      case 'practice_test':
        return 'PRACTICE';
      case 'mixed':
      case 'mixed_test':
        return 'MIXED TEST';
      case 'topic_test':
        return 'TOPIC TEST';
      case 'daily_quiz':
        return 'DAILY QUIZ';
      case 'current_affairs':
        return 'CURRENT AFFAIRS';
      case 'mock':
      case 'mock_test':
      case 'full_mock':
        return 'MOCK TEST';
      default:
        return 'GENERAL TEST';
    }
  }

  Color _testTypeBackground(dynamic value) {
    switch (value?.toString().toLowerCase()) {
      case 'pyq':
        return context.tk.primarySoft;
      case 'practice':
      case 'practice_test':
      case 'topic_test':
        return context.tk.successSoft;
      case 'mixed':
      case 'mixed_test':
      case 'daily_quiz':
      case 'current_affairs':
        return context.tk.goldSoft;
      default:
        return context.tk.surfaceSoft;
    }
  }

  void openTestInstructions(Map<String, dynamic> test) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TestInstructionsScreen(
          testId: test['id'].toString(),
          testTitle: test['title_hi']?.toString().trim().isNotEmpty == true
              ? test['title_hi'].toString()
              : test['title']?.toString() ?? 'Mock Test',
          examName: widget.subjectName,
          description: test['description']?.toString() ?? '',
          durationMinutes: (test['duration_minutes'] as num?)?.toInt() ?? 0,
          totalQuestions: (test['total_questions'] as num?)?.toInt() ?? 0,
          totalMarks: (test['total_marks'] as num?)?.toInt() ?? 0,
          negativeMarking: test['negative_marking'] == true,
          negativeMarks: (test['negative_marks'] as num?)?.toDouble() ?? 0,
          testType: test['test_type']?.toString() ?? '',
          originalExamLabels:
              (test['original_exam_labels'] as List<dynamic>?)
                      ?.map((label) => label.toString())
                      .toList() ??
                  const [],
        ),
      ),
    );
  }

  Future<void> _refreshTests() async {
    final future = loadTopicTests();
    setState(() { testsFuture = future; });
    await future;
  }

  Widget _testMetric(IconData icon, String value, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: context.tk.textSecondary),
        const SizedBox(width: 5),
        Text(value, style: TextStyle(
          color: context.tk.primary, fontSize: 12, fontWeight: FontWeight.w700,
        )),
        const SizedBox(width: 3),
        Text(label, style: TextStyle(
          color: context.tk.textSecondary, fontSize: 11,
        )),
      ],
    );
  }

  Widget _buildTestCard(Map<String, dynamic> test) {
    final title = test['title_hi']?.toString().trim().isNotEmpty == true
        ? test['title_hi'].toString()
        : test['title']?.toString() ?? 'Mock Test';
    final description = test['description']?.toString().trim() ?? '';
    final type = test['test_type']?.toString() ?? 'unclassified';
    final questionCount = (test['total_questions'] as num?)?.toInt() ?? 0;
    final duration = (test['duration_minutes'] as num?)?.toInt() ?? 0;
    final marks = (test['total_marks'] as num?)?.toString() ?? '0';
    final negativeMarking = test['negative_marking'] == true;
    final negativeMarks = (test['negative_marks'] as num?)?.toDouble() ?? 0;
    final originalExamLabels =
        (test['original_exam_labels'] as List<dynamic>?)
                ?.where((label) => label.toString().isNotEmpty)
                .map((label) => label.toString())
                .toList() ??
            [];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(16),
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
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openTestInstructions(test),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 42,
                      width: 42,
                      decoration: BoxDecoration(
                        color: context.tk.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.assignment_outlined,
                          color: context.tk.primary, size: 23),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.tk.primary, fontSize: 15,
                              fontWeight: FontWeight.w700, height: 1.3,
                            )),
                          const SizedBox(height: 7),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(
                                  color: _testTypeBackground(type),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(_testTypeLabel(type),
                                  style: TextStyle(
                                    color: context.tk.textSecondary, fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.35,
                                  )),
                              ),
                              if (test['is_attempted'] == true)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: context.tk.successSoft,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.check_circle_rounded,
                                          size: 12, color: context.tk.success),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Attempted',
                                        style: TextStyle(
                                          color: context.tk.success,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.arrow_forward_ios_rounded,
                        color: context.tk.textMuted, size: 15),
                  ],
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(description, maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.tk.textSecondary, fontSize: 12, height: 1.4,
                    )),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 14,
                  runSpacing: 9,
                  children: [
                    _testMetric(Icons.quiz_outlined, '$questionCount', 'Questions'),
                    _testMetric(Icons.timer_outlined, '$duration', 'Min'),
                    _testMetric(Icons.stars_outlined, marks, 'Marks'),
                  ],
                ),
                if (originalExamLabels.isNotEmpty) ...[
                  const SizedBox(height: 11),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: context.tk.background,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.history_edu_rounded,
                            color: context.tk.primary, size: 17),
                        const SizedBox(width: 7),
                        Expanded(child: Text(
                          'Original Exam: ${originalExamLabels.join(', ')}',
                          style: TextStyle(
                            color: context.tk.textSecondary, fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        )),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 13),
                Row(
                  children: [
                    Expanded(child: Text(
                      negativeMarking
                          ? 'Negative marking: -$negativeMarks per wrong answer'
                          : 'No negative marking',
                      style: TextStyle(
                        color: negativeMarking
                            ? context.tk.warning
                            : context.tk.success,
                        fontSize: 10, fontWeight: FontWeight.w600,
                      ),
                    )),
                    const SizedBox(width: 8),
                    Text('View Test', style: TextStyle(
                      color: context.tk.primary, fontSize: 12,
                      fontWeight: FontWeight.w700,
                    )),
                    const SizedBox(width: 4),
                    Icon(Icons.arrow_forward_rounded,
                        color: context.tk.accent, size: 17),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final navy = this.context.tk.primary;
    return Scaffold(
      backgroundColor: this.context.tk.background,
      appBar: AppBar(
        title: Text('Practice Tests / अभ्यास टेस्ट'),
        backgroundColor: context.tk.surface,
        foregroundColor: navy,
        elevation: 0,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: testsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ErrorView(
              message: 'Tests load नहीं हो पाए। Internet जाँचें और Retry करें।',
              onRetry: () { setState(() { testsFuture = loadTopicTests(); }); },
            );
          }

          final tests = snapshot.data ?? [];
          final query = _searchQuery.trim().toLowerCase();
          final filteredTests = tests.where((test) {
            final type = test['test_type']?.toString() ?? 'unclassified';
            final matchesType = selectedTestType == 'all' || type == selectedTestType;
            final isAttempted = test['is_attempted'] == true;
            final matchesAttempt = selectedAttemptFilter == 'all' ||
                (selectedAttemptFilter == 'attempted' && isAttempted) ||
                (selectedAttemptFilter == 'unattempted' && !isAttempted);
            final title = (test['title'] ?? '').toString().toLowerCase();
            final desc = (test['description'] ?? '').toString().toLowerCase();
            final matchesSearch = query.isEmpty ||
                title.contains(query) ||
                desc.contains(query);
            return matchesType && matchesAttempt && matchesSearch;
          }).toList();

          final language = LanguageService.of(context);
          if (tests.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refreshTests,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                children: [
                  const SizedBox(height: 70),
                  Icon(Icons.assignment_late_outlined,
                      color: this.context.tk.textMuted, size: 54),
                  const SizedBox(height: 14),
                  Text(
                    language.text(
                      hi: 'अभी कोई टेस्ट उपलब्ध नहीं है',
                      en: 'No tests available yet',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: navy, fontSize: 17,
                        fontWeight: FontWeight.bold)),
                  const SizedBox(height: 7),
                  Text(
                    language.text(
                      hi: 'इस टॉपिक के प्रकाशित टेस्ट यहाँ दिखाई देंगे।',
                      en: 'Published tests for this topic will appear here.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: this.context.tk.textSecondary, height: 1.5)),
                  const SizedBox(height: 16),
                  Center(child: OutlinedButton.icon(
                    onPressed: _refreshTests,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(language.text(hi: 'रीफ्रेश करें', en: 'Refresh Tests')),
                  )),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _refreshTests,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                // Subject और Topic का context header।
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [navy, this.context.tk.primary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.topicName, maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white,
                          fontSize: 17, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 3),
                      Text(widget.subjectName,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12)),
                      const SizedBox(height: 9),
                      Row(children: [
                        Icon(Icons.library_books_outlined,
                            color: this.context.tk.accent, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          language.text(
                            hi: '${tests.length} प्रकाशित टेस्ट उपलब्ध',
                            en: '${tests.length} Published Tests Available',
                          ),
                          style: const TextStyle(color: Colors.white,
                            fontSize: 12, fontWeight: FontWeight.w600)),
                      ]),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: InputDecoration(
                    hintText: language.text(
                      hi: 'टेस्ट खोजें...',
                      en: 'Search tests...',
                    ),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                    filled: true,
                    fillColor: context.tk.surface,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(color: this.context.tk.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(color: this.context.tk.border),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text('Choose Practice Type',
                  style: TextStyle(color: navy, fontSize: 17,
                      fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('अपनी तैयारी के अनुसार Test Type और Status चुनें',
                  style: TextStyle(color: this.context.tk.textSecondary, fontSize: 12)),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: 7,
                    children: [
                      _buildTestTypeChip(tests, 'all', 'All'),
                      _buildTestTypeChip(tests, 'pyq', 'PYQ'),
                      _buildTestTypeChip(tests, 'practice_test', 'Practice'),
                      _buildTestTypeChip(tests, 'mixed', 'Mixed'),
                      _buildTestTypeChip(tests, 'unclassified', 'Other'),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: 7,
                    children: [
                    for (final option in const [
                      ('all', 'All Status'),
                      ('unattempted', 'Unattempted'),
                      ('attempted', 'Attempted'),
                    ])
                      ChoiceChip(
                        selected: selectedAttemptFilter == option.$1,
                        label: Text(option.$2),
                        visualDensity: VisualDensity.compact,
                        selectedColor: this.context.tk.primarySoft,
                        backgroundColor: this.context.tk.surface,
                        labelStyle: TextStyle(
                          color: selectedAttemptFilter == option.$1
                              ? this.context.tk.primary
                              : this.context.tk.textSecondary,
                          fontSize: 11.5,
                          fontWeight: selectedAttemptFilter == option.$1
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                        onSelected: (_) => setState(
                          () => selectedAttemptFilter = option.$1,
                        ),
                      ),
                  ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(child: Text('Available Tests',
                    style: TextStyle(color: navy, fontSize: 17,
                        fontWeight: FontWeight.bold))),
                  Text('${filteredTests.length} tests',
                    style: TextStyle(color: this.context.tk.textSecondary,
                      fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
                const SizedBox(height: 11),
                if (filteredTests.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Column(children: [
                      Icon(Icons.filter_alt_off_rounded,
                          color: this.context.tk.textMuted, size: 42),
                      const SizedBox(height: 10),
                      Text('इस फ़िल्टर में कोई Test नहीं मिला',
                        style: TextStyle(color: navy,
                            fontWeight: FontWeight.w700)),
                      const SizedBox(height: 5),
                      Text('दूसरा Type, Status या Search चुनकर देखें।',
                        style: TextStyle(color: this.context.tk.textSecondary,
                            fontSize: 12)),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            selectedTestType = 'all';
                            selectedAttemptFilter = 'all';
                            _searchQuery = '';
                          });
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('Clear Filters'),
                      ),
                    ]),
                  )
                else
                  ...filteredTests.map(_buildTestCard),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// ------------------------------------------------------------
/// REUSABLE UI COMPONENTS
/// ------------------------------------------------------------

