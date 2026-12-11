
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'testkosh_theme.dart';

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

  // Supabase Database से सभी Published Tests प्राप्त करें
  Future<List<Map<String, dynamic>>> loadTests() async {
    final supabase = Supabase.instance.client;

    final response = await supabase
        .from('tests')
        .select(
          'id, title, title_hi, title_en, description, duration_minutes, '
          'total_questions, total_marks, negative_marking, '
          'negative_marks, test_type, original_exam_name, '
          'original_exam_year, exam_shift',
        )
        .eq('is_published', true)
        .order('created_at', ascending: false);

    // प्राप्त Data को List में बदलें
    return response.map<Map<String, dynamic>>((test) {
      return Map<String, dynamic>.from(test);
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

  // Instructions Screen खोलने का Function
  void openTestInstructions({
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
  }) {
    Navigator.push(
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

        // Search के अनुसार Test Title और Exam Name Filter करें।
        final filteredTests = tests.where((test) {
          final examName = test['original_exam_name']?.toString() ?? '';
          final searchableText =
              "${test['title'] ?? ''} ${test['title_hi'] ?? ''} ${test['title_en'] ?? ''} $examName ${test['original_exam_name'] ?? ''}".toLowerCase();
          return searchableText.contains(searchQuery.trim().toLowerCase());
        }).toList();

        // सभी Published Tests की Searchable List दिखाएँ
        return RefreshIndicator(
          onRefresh: refreshTests,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Navy Gradient Header: My Tests Screen का मुख्य परिचय
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [this.context.tk.primary, this.context.tk.primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'अपनी तैयारी को परखें',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${tests.length} Published Tests उपलब्ध हैं',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: Icon(
                        Icons.assignment_rounded,
                        color: Colors.white,
                        size: 29,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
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
                        'Available Mock Tests',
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
              TextField(
                controller: searchController,
                onChanged: (value) => setState(() => searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Test या Exam खोजें / Search',
                  prefixIcon: Icon(Icons.search),
                  suffixIcon: searchQuery.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            // Controller और Filter दोनों को एक साथ Clear करें
                            searchController.clear();
                            setState(() => searchQuery = '');
                          },
                          icon: Icon(Icons.close),
                        ),
                  filled: true,
                  fillColor: this.context.tk.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (filteredTests.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(
                    child: Text('कोई Test नहीं मिला। Search बदलकर देखें।'),
                  ),
                ),
              // प्रत्येक Filtered Test का Card बनाएँ
              ...filteredTests.map((test) => testCard(test)),
            ],
          ),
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