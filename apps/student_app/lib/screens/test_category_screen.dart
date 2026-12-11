import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/language_service.dart';
import 'test_instructions_screen.dart';
import 'testkosh_theme.dart';

// PYQ, MCQ Practice और Current Affairs के Published Tests की साझा सूची।
class TestCategoryScreen extends StatefulWidget {
  final String testType;
  final String titleHindi;
  final String titleEnglish;
  final String descriptionHindi;
  final String descriptionEnglish;
  final IconData icon;

  const TestCategoryScreen({
    super.key,
    required this.testType,
    required this.titleHindi,
    required this.titleEnglish,
    required this.descriptionHindi,
    required this.descriptionEnglish,
    required this.icon,
  });

  @override
  State<TestCategoryScreen> createState() => _TestCategoryScreenState();
}

class _TestCategoryScreenState extends State<TestCategoryScreen> {
  late Future<List<Map<String, dynamic>>> _testsFuture;
  String? _selectedExamKey;
  String? _selectedExamLabel;

  @override
  void initState() {
    super.initState();
    _testsFuture = _loadTests();
  }

  // केवल चुनी हुई Category के Published Tests दिखाएँ।
  Future<List<Map<String, dynamic>>> _loadTests() async {
    final response = await Supabase.instance.client
        .from('tests')
        .select(
          'id, title, description, duration_minutes, total_questions, '
          'total_marks, negative_marking, negative_marks, test_type, '
          'original_exam_name, original_exam_year, exam_shift',
        )
        .eq('is_published', true)
        .eq('test_type', widget.testType)
        .order('created_at', ascending: false);

    return (response as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> _refresh() async {
    final future = _loadTests();
    setState(() => _testsFuture = future);
    await future;
  }

  int _toInt(dynamic value) => (value as num?)?.toInt() ?? 0;
  double _toDouble(dynamic value) => (value as num?)?.toDouble() ?? 0;

  // PYQ के मुख्य exams को fixed folders में रखें; बाकी सब Other में जाएँ।
  String _pyqFolderKey(String examName) {
    final name = examName.trim().toLowerCase();
    if (name.contains('cet')) return 'cet';
    if (name.contains('ras')) return 'ras';
    if (name.contains('reet')) return 'reet';
    if (name.contains('rajasthan police') || name.contains('police')) {
      return 'rajasthan_police';
    }
    if (name.contains('patwari')) return 'patwari';
    return 'other';
  }

  String _pyqFolderLabel(String key, dynamic language) {
    switch (key) {
      case 'rajasthan':
        return 'Rajasthan';
      case 'india':
        return 'India';
      case 'cet':
        return 'CET';
      case 'ras':
        return 'RAS';
      case 'reet':
        return 'REET';
      case 'rajasthan_police':
        return 'Rajasthan Police';
      case 'patwari':
        return 'Patwari';
      default:
        return language.text(hi: 'Other (अन्य परीक्षाएँ)', en: 'Other');
    }
  }

  void _openTest(Map<String, dynamic> test) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TestInstructionsScreen(
          testId: test['id'].toString(),
          testTitle: test['title']?.toString() ?? widget.titleEnglish,
          examName: test['original_exam_name']?.toString() ?? widget.titleEnglish,
          description: test['description']?.toString() ?? '',
          durationMinutes: _toInt(test['duration_minutes']),
          totalQuestions: _toInt(test['total_questions']),
          totalMarks: _toInt(test['total_marks']),
          negativeMarking: test['negative_marking'] == true,
          negativeMarks: _toDouble(test['negative_marks']),
          testType: widget.testType,
        ),
      ),
    );
  }

  Widget _metric(IconData icon, String value, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: context.tk.textSecondary),
        const SizedBox(width: 5),
        Text('$value $label',
            style: TextStyle(
              color: context.tk.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            )),
      ],
    );
  }

  Widget _testCard(Map<String, dynamic> test, dynamic language) {
    final title = test['title']?.toString() ?? widget.titleEnglish;
    final questions = _toInt(test['total_questions']);
    final duration = _toInt(test['duration_minutes']);
    final marks = _toInt(test['total_marks']);
    final negative = test['negative_marking'] == true;
    final negativeMarks = _toDouble(test['negative_marks']);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: context.tk.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.tk.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openTest(test),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: context.tk.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(widget.icon, color: context.tk.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.tk.primary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: context.tk.accent),
                ],
              ),
              if ((test['description']?.toString().trim() ?? '').isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  test['description'].toString(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.tk.textSecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  if (test['original_exam_year'] != null)
                    _metric(Icons.calendar_today_outlined, test['original_exam_year'].toString(), language.text(hi: 'वर्ष', en: 'Year')),
                  if ((test['exam_shift']?.toString().trim() ?? '').isNotEmpty)
                    _metric(Icons.schedule_rounded, test['exam_shift'].toString(), language.text(hi: 'शिफ्ट', en: 'Shift')),
                  _metric(Icons.quiz_outlined, '$questions',
                      language.text(hi: 'प्रश्न', en: 'Questions')),
                  _metric(Icons.timer_outlined, '$duration',
                      language.text(hi: 'मिनट', en: 'Minutes')),
                  _metric(Icons.stars_outlined, '$marks',
                      language.text(hi: 'अंक', en: 'Marks')),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      negative
                          ? language.text(
                              hi: 'गलत उत्तर पर -$negativeMarks अंक',
                              en: '-$negativeMarks for each wrong answer',
                            )
                          : language.text(
                              hi: 'Negative Marking नहीं',
                              en: 'No Negative Marking',
                            ),
                      style: TextStyle(
                        color: negative
                            ? context.tk.warning
                            : context.tk.success,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    language.text(hi: 'टेस्ट शुरू करें', en: 'Start Test'),
                    style: TextStyle(
                      color: context.tk.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward_rounded,
                      color: context.tk.accent, size: 17),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final language = LanguageService.of(context);
    return PopScope(
      canPop: _selectedExamKey == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedExamKey != null) {
          setState(() {
            _selectedExamKey = null;
            _selectedExamLabel = null;
          });
        }
      },
      child: Scaffold(
        backgroundColor: context.tk.background,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: _selectedExamKey == null
                ? language.text(hi: 'वापस जाएँ', en: 'Go back')
                : language.text(hi: 'सभी श्रेणियाँ', en: 'All categories'),
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (_selectedExamKey != null) {
                setState(() {
                  _selectedExamKey = null;
                  _selectedExamLabel = null;
                });
              } else {
                Navigator.maybePop(context);
              }
            },
          ),
          title: Text(
            _selectedExamLabel ??
                language.text(hi: widget.titleHindi, en: widget.titleEnglish),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          backgroundColor: context.tk.surface,
          foregroundColor: context.tk.primary,
          elevation: 0,
        ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _testsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          // PYQ के मुख्य folders को Supabase query fail होने पर भी दिखाएँ।
          // किसी folder के अंदर जाने पर query error स्पष्ट रूप से दिखेगा।
          if (snapshot.hasError &&
              ((widget.testType != 'pyq' && widget.testType != 'current_affairs') ||
                  _selectedExamKey != null)) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 90),
                Icon(Icons.cloud_off_rounded,
                    size: 52, color: context.tk.warning),
                const SizedBox(height: 14),
                Text(
                  language.text(
                    hi: 'टेस्ट लोड नहीं हो सके',
                    en: 'Could not load tests',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.tk.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  language.text(
                    hi: 'कृपया इंटरनेट कनेक्शन जाँचें और दोबारा प्रयास करें।',
                    en: 'Please check your internet connection and try again.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: context.tk.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 14),
                Center(
                  child: OutlinedButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(language.text(
                        hi: 'दोबारा प्रयास करें', en: 'Retry')),
                  ),
                ),
              ],
            );
          }

          final tests = snapshot.data ?? [];
          final pyqFolders = <String, List<Map<String, dynamic>>>{};
          if (widget.testType == 'pyq' || widget.testType == 'current_affairs') {
            for (final test in tests) {
              final rawName = (test['original_exam_name'] ?? '').toString().trim().toLowerCase();
              if (widget.testType == 'current_affairs') {
                final folderKey = rawName.contains('rajasthan') ? 'rajasthan' :
                    (rawName == 'india' || rawName.contains('national')) ? 'india' : null;
                if (folderKey != null) {
                  pyqFolders.putIfAbsent(folderKey, () => []).add(test);
                }
              } else {
                final folderKey = _pyqFolderKey(rawName);
                pyqFolders.putIfAbsent(folderKey, () => []).add(test);
              }
            }
          }
          // Category के अनुसार fixed folders का क्रम।
          final folderOrder = widget.testType == 'current_affairs'
              ? const ['rajasthan', 'india']
              : const [
                  'cet',
                  'ras',
                  'reet',
                  'rajasthan_police',
                  'patwari',
                  'other',
                ];
          // सभी मुख्य folders हमेशा दिखाएँ, भले उनमें अभी कोई published paper न हो।
          final folderEntries = folderOrder
              .map((key) => MapEntry(
                    key,
                    pyqFolders[key] ?? <Map<String, dynamic>>[],
                  ))
              .toList();
          final selectedFolderTests = _selectedExamKey == null
              ? <Map<String, dynamic>>[]
              : (pyqFolders[_selectedExamKey!] ?? <Map<String, dynamic>>[]);
          final displayTests =
              (widget.testType == 'pyq' || widget.testType == 'current_affairs')
                  ? selectedFolderTests
                  : tests;
          final showingPyqFolders =
              (widget.testType == 'pyq' || widget.testType == 'current_affairs') &&
                  _selectedExamKey == null;
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [context.tk.primary, context.tk.primary],
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Icon(widget.icon, color: Colors.white, size: 34),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              language.text(
                                  hi: widget.titleHindi,
                                  en: widget.titleEnglish),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              language.text(
                                  hi: widget.descriptionHindi,
                                  en: widget.descriptionEnglish),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 9),
                            Text(
                              language.text(
                                  hi: showingPyqFolders
                                      ? '${folderEntries.length} परीक्षाएँ उपलब्ध'
                                      : '${displayTests.length} पेपर उपलब्ध',
                                  en: showingPyqFolders
                                      ? '${folderEntries.length} exams available'
                                      : '${displayTests.length} papers available'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (showingPyqFolders)
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: folderEntries.map((entry) {
                      final folderName = _pyqFolderLabel(entry.key, language);
                      final count = entry.value.length;
                      final dark = Theme.of(context).brightness == Brightness.dark;
                      final accent = switch (entry.key) {
                        'rajasthan' => const Color(0xFF8B1E3F),
                        'india' => const Color(0xFF315B9A),
                        'cet' => const Color(0xFF8B1E3F),
                        'ras' => const Color(0xFFA65B13),
                        'reet' => const Color(0xFF286B4C),
                        'rajasthan_police' => const Color(0xFF315B9A),
                        'patwari' => const Color(0xFF70469A),
                        _ => const Color(0xFF546E7A),
                      };
                      final folderIcon = switch (entry.key) {
                        'rajasthan' => Icons.account_balance_rounded,
                        'india' => Icons.flag_rounded,
                        'cet' => Icons.school_rounded,
                        'ras' => Icons.account_balance_rounded,
                        'reet' => Icons.menu_book_rounded,
                        'rajasthan_police' => Icons.shield_rounded,
                        'patwari' => Icons.description_rounded,
                        _ => Icons.layers_rounded,
                      };
                      return SizedBox(
                        width: (MediaQuery.of(context).size.width - 44) / 2,
                        child: Material(
                          color: dark ? context.tk.surface : accent.withValues(alpha: 0.075),
                          borderRadius: BorderRadius.circular(19),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(19),
                            onTap: () => setState(() {
                              _selectedExamKey = entry.key;
                              _selectedExamLabel = folderName;
                            }),
                            child: Container(
                              height: 154,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(19),
                                border: Border.all(color: dark ? context.tk.border : accent.withValues(alpha: 0.18)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        width: 43,
                                        height: 43,
                                        decoration: BoxDecoration(
                                          color: accent.withValues(alpha: dark ? 0.22 : 0.13),
                                          borderRadius: BorderRadius.circular(13),
                                        ),
                                        child: Icon(folderIcon, color: accent, size: 24),
                                      ),
                                      Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: accent.withValues(alpha: dark ? 0.22 : 0.12),
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            '$count ${language.text(hi: 'पेपर', en: 'Papers')}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(color: accent, fontSize: 10, fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Spacer(),
                                  Text(
                                    folderName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: dark ? context.tk.textPrimary : accent,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          count == 0
                                              ? language.text(hi: 'अभी पेपर नहीं हैं', en: 'No papers yet')
                                              : language.text(hi: 'पेपर देखें', en: 'View papers'),
                                          style: TextStyle(color: context.tk.textSecondary, fontSize: 11, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                      Icon(Icons.arrow_outward_rounded, color: dark ? context.tk.accent : accent, size: 17),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  )
                else if (tests.isEmpty || displayTests.isEmpty)
                  ListView(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(vertical: 35),
                    children: [
                      Icon(widget.icon,
                          size: 54, color: context.tk.textMuted),
                      const SizedBox(height: 14),
                      Text(
                        language.text(
                            hi: 'अभी कोई टेस्ट उपलब्ध नहीं है',
                            en: 'No tests available yet'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: context.tk.primary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        language.text(
                          hi: 'इस Category में नया टेस्ट प्रकाशित होते ही यहाँ दिखाई देगा।',
                          en: 'Published tests in this category will appear here.',
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: context.tk.textSecondary, height: 1.5),
                      ),
                    ],
                  )
                else
                  ...displayTests.map((test) => _testCard(test, language)),
              ],
            ),
          );
        },
      ),
      ),
    );
  }
}