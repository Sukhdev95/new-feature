import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'testkosh_theme.dart';

import '../services/language_service.dart';
import 'answer_review_screen.dart';
import 'result_screen.dart';
import 'test_instructions_screen.dart';

// Daily Quiz Dashboard - उपलब्ध Quiz और विद्यार्थी की Attempt स्थिति।
class DailyQuizScreen extends StatefulWidget {
  const DailyQuizScreen({super.key});

  @override
  State<DailyQuizScreen> createState() => _DailyQuizScreenState();
}

class _DailyQuizScreenState extends State<DailyQuizScreen> {
  Color get navy => context.tk.primary;
  Color get orange => context.tk.accent;
  Color get pageBackground => context.tk.background;

  late Future<_DailyQuizData> dailyQuizFuture;
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'all';
  String _dateFilter = 'all'; // all | today | week | month
  String _scoreFilter = 'all'; // all | needs_retry | strong

  @override
  void initState() {
    super.initState();
    dailyQuizFuture = _loadDailyQuizzes();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // केवल Published Daily Quiz और वर्तमान विद्यार्थी के Submitted Attempts लाएँ।
  Future<_DailyQuizData> _loadDailyQuizzes() async {
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;
    if (user == null) throw Exception('कृपया दोबारा Login करें।');

    final response = await supabase
        .from('tests')
        .select(
          'id, title, title_hi, title_en, description, duration_minutes, '
          'total_questions, total_marks, negative_marking, negative_marks, '
          'test_type, original_exam_name, created_at',
        )
        .eq('is_published', true)
        .eq('test_type', 'daily_quiz')
        .order('created_at', ascending: false);

    final quizzes = (response as List<dynamic>)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();

    if (quizzes.isEmpty) {
      return const _DailyQuizData(quizzes: [], latestAttempts: {});
    }

    final quizIds = quizzes
        .map((quiz) => quiz['id']?.toString())
        .whereType<String>()
        .toList();

    // केवल Login किए हुए विद्यार्थी के Submitted Attempts पढ़ें।
    final attemptsResponse = await supabase
        .from('test_attempts')
        .select('id, test_id, created_at, obtained_marks, total_marks')
        .eq('user_id', user.id)
        .eq('status', 'submitted')
        .inFilter('test_id', quizIds)
        .order('created_at', ascending: false);

    final latestAttempts = <String, Map<String, dynamic>>{};
    for (final item in attemptsResponse as List<dynamic>) {
      final attempt = Map<String, dynamic>.from(item as Map);
      final testId = attempt['test_id']?.toString();
      if (testId != null && !latestAttempts.containsKey(testId)) {
        latestAttempts[testId] = attempt;
      }
    }

    return _DailyQuizData(quizzes: quizzes, latestAttempts: latestAttempts);
  }

  Future<void> _refresh() async {
    setState(() => dailyQuizFuture = _loadDailyQuizzes());
    await dailyQuizFuture;
  }

  int _toInt(dynamic value) => (value as num?)?.toInt() ?? 0;
  double _toDouble(dynamic value) => (value as num?)?.toDouble() ?? 0;

  String _examName(Map<String, dynamic> quiz) {
    return quiz['original_exam_name']?.toString() ?? '';
  }

  String _quizTitle(Map<String, dynamic> quiz, LanguageService language) {
    final hi = quiz['title_hi']?.toString().trim() ?? '';
    final en = quiz['title_en']?.toString().trim() ?? '';
    final fallback = quiz['title']?.toString().trim() ?? 'Daily Quiz';
    if (language.isHindi) {
      return hi.isNotEmpty ? hi : (fallback.isNotEmpty ? fallback : en);
    }
    return en.isNotEmpty ? en : (fallback.isNotEmpty ? fallback : hi);
  }

  // Instructions से वापस आने पर Quiz list और latest Attempt status दोबारा Load करें।
  Future<void> _openInstructions(
    Map<String, dynamic> quiz,
    LanguageService language,
  ) async {
    final examName = _examName(quiz);
    final title = _quizTitle(quiz, language);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TestInstructionsScreen(
          testId: quiz['id'].toString(),
          testTitle: title,
          testTitleEnglish: quiz['title_en']?.toString() ?? '',
          examName: examName.isEmpty
              ? language.text(hi: 'दैनिक क्विज', en: 'Daily Quiz')
              : examName,
          description: quiz['description']?.toString() ?? '',
          durationMinutes: _toInt(quiz['duration_minutes']),
          totalQuestions: _toInt(quiz['total_questions']),
          totalMarks: _toInt(quiz['total_marks']),
          negativeMarking: quiz['negative_marking'] == true,
          negativeMarks: _toDouble(quiz['negative_marks']),
          testType: 'daily_quiz',
        ),
      ),
    );

    // Quiz submit करके लौटने पर पुराना "Start Quiz" status न दिखे।
    if (!mounted) return;
    setState(() => dailyQuizFuture = _loadDailyQuizzes());
  }

  void _openResult(
    Map<String, dynamic> quiz,
    Map<String, dynamic> attempt,
    LanguageService language,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ResultScreen(
          attemptId: attempt['id'].toString(),
          testTitle: _quizTitle(quiz, language),
        ),
      ),
    );
  }

  void _openReview(
    Map<String, dynamic> quiz,
    Map<String, dynamic> attempt,
    LanguageService language,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AnswerReviewScreen(
          attemptId: attempt['id'].toString(),
          testTitle: _quizTitle(quiz, language),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final language = LanguageService.of(context);
    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        backgroundColor: this.context.tk.surface,
        foregroundColor: navy,
        elevation: 0,
        title: Text(
          language.text(hi: 'डेली क्विज', en: 'Daily Quiz'),
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
      ),
      body: FutureBuilder<_DailyQuizData>(
        future: dailyQuizFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _messageState(
              language.text(hi: 'Daily Quiz लोड नहीं हो सका', en: 'Could not load Daily Quiz'),
              language.text(hi: 'कृपया इंटरनेट कनेक्शन जाँचें और दोबारा प्रयास करें।', en: 'Please check your internet connection and try again.'),
              language.text(hi: 'Retry करें', en: 'Retry'),
              _refresh,
            );
          }

          final data = snapshot.data ??
              const _DailyQuizData(quizzes: [], latestAttempts: {});
          if (data.quizzes.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 100),
                  Icon(Icons.event_available_rounded, color: navy, size: 58),
                  const SizedBox(height: 16),
                  Text(
                    language.text(hi: 'अभी Daily Quiz उपलब्ध नहीं है', en: 'No Daily Quiz available yet'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    language.text(hi: 'नया Daily Quiz प्रकाशित होते ही यहाँ दिखाई देगा। Refresh करके दोबारा देखें।', en: 'A Daily Quiz will appear here when one is published. Refresh to check again.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: this.context.tk.textSecondary, fontSize: 12, height: 1.5),
                  ),
                ],
              ),
            );
          }

          final completed = data.latestAttempts.length;
          final available = data.quizzes.length - completed;

          // Search, Status, Date और Score Filter के अनुसार Quiz List तैयार करें।
          final query = _searchController.text.trim().toLowerCase();
          final now = DateTime.now();
          final visibleQuizzes = data.quizzes.where((quiz) {
            final attempt = data.latestAttempts[quiz['id'].toString()];
            final isCompleted = attempt != null;
            final matchesStatus = _selectedFilter == 'all' ||
                (_selectedFilter == 'new' && !isCompleted) ||
                (_selectedFilter == 'completed' && isCompleted);
            if (!matchesStatus) return false;

            if (_dateFilter != 'all') {
              final created = DateTime.tryParse(
                quiz['created_at']?.toString() ?? '',
              )?.toLocal();
              if (created == null) return false;
              if (_dateFilter == 'today') {
                final sameDay = created.year == now.year &&
                    created.month == now.month &&
                    created.day == now.day;
                if (!sameDay) return false;
              } else if (_dateFilter == 'week') {
                if (now.difference(created).inDays > 7) return false;
              } else if (_dateFilter == 'month') {
                if (now.difference(created).inDays > 30) return false;
              }
            }

            if (_scoreFilter != 'all') {
              if (!isCompleted) return false;
              final obtained = _toDouble(attempt['obtained_marks']);
              final total = _toDouble(attempt['total_marks']);
              final pct = total > 0 ? (obtained / total) * 100 : 0.0;
              if (_scoreFilter == 'needs_retry' && pct >= 70) return false;
              if (_scoreFilter == 'strong' && pct < 70) return false;
            }

            final searchableText = [
              quiz['title'],
              quiz['title_hi'],
              quiz['title_en'],
              quiz['description'],
              _examName(quiz),
            ].whereType<Object>().join(' ').toLowerCase();
            return query.isEmpty || searchableText.contains(query);
          }).toList();

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [navy, this.context.tk.primary]),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(language.text(hi: 'आज की तैयारी का छोटा लक्ष्य', en: 'Your Daily Preparation Goal'), style: const TextStyle(color: Colors.white70, fontSize: 11)),
                            const SizedBox(height: 4),
                            Text(language.text(hi: 'हर दिन अभ्यास, सफलता के करीब', en: 'Practice Daily. Progress Every Day.'), style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.25, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 5),
                            Text(language.text(hi: '$completed Quiz पूरे • $available बाकी', en: '$completed completed • $available available'), style: const TextStyle(color: Colors.white70, fontSize: 11)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Icon(Icons.bolt_rounded, color: this.context.tk.accent, size: 36),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(language.text(hi: 'उपलब्ध Daily Quizzes', en: 'Available Daily Quizzes'), style: TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  language.text(
                    hi: 'Quiz चुनें और अपनी तैयारी जाँचें।',
                    en: 'Choose a quiz and check your preparation.',
                  ),
                  style: TextStyle(
                    color: this.context.tk.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 13),

                // Quiz Title, Description या Exam Name से खोजें।
                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: language.text(
                      hi: 'Daily Quiz खोजें...',
                      en: 'Search daily quizzes...',
                    ),
                    prefixIcon: Icon(Icons.search_rounded, color: navy),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: language.text(
                              hi: 'खोज साफ करें',
                              en: 'Clear search',
                            ),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            icon: Icon(Icons.close_rounded),
                          ),
                    filled: true,
                    fillColor: this.context.tk.surface,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: this.context.tk.border,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: this.context.tk.border,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: navy),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // All / New / Completed Filter।
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _filterChip(
                      value: 'all',
                      label: language.text(hi: 'सभी', en: 'All'),
                      count: data.quizzes.length,
                    ),
                    _filterChip(
                      value: 'new',
                      label: language.text(hi: 'नए', en: 'New'),
                      count: available,
                    ),
                    _filterChip(
                      value: 'completed',
                      label: language.text(hi: 'पूरे हुए', en: 'Completed'),
                      count: completed,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Date Range & Score Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _secondaryChip(
                        label: language.text(hi: 'आज', en: 'Today'),
                        selected: _dateFilter == 'today',
                        onTap: () => setState(() =>
                            _dateFilter = _dateFilter == 'today' ? 'all' : 'today'),
                      ),
                      const SizedBox(width: 7),
                      _secondaryChip(
                        label: language.text(hi: 'पिछले 7 दिन', en: 'Last 7 Days'),
                        selected: _dateFilter == 'week',
                        onTap: () => setState(() =>
                            _dateFilter = _dateFilter == 'week' ? 'all' : 'week'),
                      ),
                      const SizedBox(width: 7),
                      _secondaryChip(
                        label: language.text(hi: 'इस माह', en: 'Last 30 Days'),
                        selected: _dateFilter == 'month',
                        onTap: () => setState(() =>
                            _dateFilter = _dateFilter == 'month' ? 'all' : 'month'),
                      ),
                      const SizedBox(width: 7),
                      _secondaryChip(
                        label: language.text(hi: 'कम स्कोर (<70%)', en: 'Retry (<70%)'),
                        selected: _scoreFilter == 'needs_retry',
                        onTap: () => setState(() => _scoreFilter =
                            _scoreFilter == 'needs_retry' ? 'all' : 'needs_retry'),
                      ),
                      const SizedBox(width: 7),
                      _secondaryChip(
                        label: language.text(hi: 'मज़बूत (≥70%)', en: 'Strong (≥70%)'),
                        selected: _scoreFilter == 'strong',
                        onTap: () => setState(() => _scoreFilter =
                            _scoreFilter == 'strong' ? 'all' : 'strong'),
                      ),
                      if (_dateFilter != 'all' ||
                          _scoreFilter != 'all' ||
                          _selectedFilter != 'all' ||
                          _searchController.text.isNotEmpty) ...[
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
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _selectedFilter = 'all';
                              _dateFilter = 'all';
                              _scoreFilter = 'all';
                            });
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                if (visibleQuizzes.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 28,
                    ),
                    decoration: BoxDecoration(
                      color: context.tk.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: this.context.tk.border),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          color: this.context.tk.textMuted,
                          size: 38,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          language.text(
                            hi: 'कोई Quiz नहीं मिला',
                            en: 'No quizzes found',
                          ),
                          style: TextStyle(
                            color: navy,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          language.text(
                            hi: 'Search या Filter बदलकर देखें।',
                            en: 'Try another search or filter.',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: this.context.tk.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        if (_searchController.text.isNotEmpty ||
                            _selectedFilter != 'all' ||
                            _dateFilter != 'all' ||
                            _scoreFilter != 'all') ...[
                          const SizedBox(height: 12),
                          TextButton.icon(
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _selectedFilter = 'all';
                                _dateFilter = 'all';
                                _scoreFilter = 'all';
                              });
                            },
                            icon: const Icon(Icons.filter_alt_off_rounded),
                            label: Text(
                              language.text(
                                hi: 'Filter साफ करें',
                                en: 'Clear filters',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                else
                  ...visibleQuizzes.map((quiz) {
                  final attempt = data.latestAttempts[quiz['id'].toString()];
                  final done = attempt != null;
                  final examName = _examName(quiz);
                  final duration = _toInt(quiz['duration_minutes']);
                  final questions = _toInt(quiz['total_questions']);
                  final marks = _toInt(quiz['total_marks']);
                  final obtained = done ? _toDouble(attempt['obtained_marks']) : 0;
                  final maximum = done ? _toDouble(attempt['total_marks']) : 0;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.tk.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: done ? this.context.tk.successSoft : this.context.tk.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              height: 42,
                              width: 42,
                              decoration: BoxDecoration(color: this.context.tk.goldSoft, borderRadius: BorderRadius.circular(13)),
                              child: Icon(Icons.quiz_rounded, color: orange),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _quizTitle(quiz, language),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: this.context.tk.textPrimary,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    if (examName.isNotEmpty)
                                      Text(
                                        examName,
                                        style: TextStyle(
                                          color: this.context.tk.textSecondary,
                                          fontSize: 11,
                                        ),
                                      ),
                                  ],
                                ),
                            ),
                            const SizedBox(width: 8),
                            Text(done ? language.text(hi: 'पूरा हुआ', en: 'Completed') : language.text(hi: 'नया', en: 'New'), style: TextStyle(color: done ? this.context.tk.success : navy, fontSize: 10, fontWeight: FontWeight.w800)),
                          ],
                        ),
                        if ((quiz['description']?.toString() ?? '').trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(quiz['description'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: this.context.tk.textSecondary, fontSize: 12, height: 1.4)),
                        ],
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 14,
                          runSpacing: 8,
                          children: [
                            _meta(Icons.help_outline_rounded, '$questions ${language.text(hi: 'प्रश्न', en: 'Questions')}'),
                            _meta(Icons.timer_outlined, '$duration ${language.text(hi: 'मिनट', en: 'Min')}'),
                            _meta(Icons.stars_outlined, '$marks ${language.text(hi: 'अंक', en: 'Marks')}'),
                            if (quiz['negative_marking'] == true)
                              _meta(Icons.remove_circle_outline_rounded, '${_toDouble(quiz['negative_marks'])} Negative'),
                          ],
                        ),
                        if (done) ...[
                          const SizedBox(height: 12),
                          Text(language.text(hi: 'आपने यह Quiz पूरा कर लिया है। Score: $obtained / $maximum', en: 'You completed this quiz. Score: $obtained / $maximum'), style: TextStyle(color: this.context.tk.success, fontSize: 12, fontWeight: FontWeight.w700)),
                        ],
                        const SizedBox(height: 13),
                        SizedBox(
                          width: double.infinity,
                          child: done
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: () => _openResult(
                                              quiz,
                                              attempt,
                                              language,
                                            ),
                                            icon: const Icon(
                                              Icons.analytics_outlined,
                                              size: 18,
                                            ),
                                            label: Text(
                                              language.text(
                                                hi: 'परिणाम',
                                                en: 'Result',
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            onPressed: () => _openReview(
                                              quiz,
                                              attempt,
                                              language,
                                            ),
                                            icon: const Icon(
                                              Icons.fact_check_outlined,
                                              size: 18,
                                            ),
                                            label: Text(
                                              language.text(
                                                hi: 'उत्तर देखें',
                                                en: 'Review',
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    ElevatedButton.icon(
                                      onPressed: () =>
                                          _openInstructions(quiz, language),
                                      icon: const Icon(
                                        Icons.replay_rounded,
                                        size: 18,
                                      ),
                                      label: Text(
                                        language.text(
                                          hi: 'फिर से दें',
                                          en: 'Re-attempt Quiz',
                                        ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: orange,
                                        foregroundColor: Colors.white,
                                      ),
                                    ),
                                  ],
                                )
                              : ElevatedButton.icon(
                                  onPressed: () =>
                                      _openInstructions(quiz, language),
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: Text(
                                    language.text(
                                      hi: 'Quiz शुरू करें',
                                      en: 'Start Quiz',
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: orange,
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 6),
                Text(
                  language.text(hi: 'Quiz शुरू करने से पहले निर्देश ध्यान से पढ़ें। Submit होने के बाद इसी स्क्रीन से Result देख सकते हैं।', en: 'Read the instructions before starting. After submission, open your result from this screen.'),
                  style: TextStyle(color: this.context.tk.warning, fontSize: 11, height: 1.5),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // Quiz List के लिए Status Filter Chip।
  Widget _filterChip({
    required String value,
    required String label,
    required int count,
  }) {
    final selected = _selectedFilter == value;
    return ChoiceChip(
      selected: selected,
      label: Text('$label ($count)'),
      selectedColor: context.tk.primarySoft,
      backgroundColor: context.tk.surface,
      labelStyle: TextStyle(
        color: selected ? navy : context.tk.textSecondary,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
        fontSize: 11,
      ),
      side: BorderSide(
        color: selected ? navy.withValues(alpha: 0.25) : context.tk.border,
      ),
      onSelected: (_) => setState(() => _selectedFilter = value),
    );
  }

  Widget _secondaryChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      selected: selected,
      label: Text(label),
      selectedColor: context.tk.primarySoft,
      backgroundColor: context.tk.surface,
      labelStyle: TextStyle(
        color: selected ? navy : context.tk.textSecondary,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        fontSize: 11,
      ),
      side: BorderSide(
        color: selected ? navy : context.tk.border,
      ),
      onSelected: (_) => onTap(),
    );
  }

  Widget _meta(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: context.tk.textSecondary),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(color: context.tk.textSecondary, fontSize: 11, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _messageState(
    String title,
    String message,
    String action,
    VoidCallback onPressed, {
    String? details,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, color: context.tk.textMuted, size: 48),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: context.tk.textSecondary, fontSize: 12)),
            if (details != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.tk.goldSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SelectableText(
                  details,
                  style: TextStyle(color: context.tk.warning, fontSize: 11),
                ),
              ),
            ],
            const SizedBox(height: 14),
            ElevatedButton.icon(onPressed: onPressed, icon: Icon(Icons.refresh_rounded), label: Text(action)),
          ],
        ),
      ),
    );
  }
}

// Quiz List और विद्यार्थी की Latest Attempt Data।
class _DailyQuizData {
  final List<Map<String, dynamic>> quizzes;
  final Map<String, Map<String, dynamic>> latestAttempts;

  const _DailyQuizData({required this.quizzes, required this.latestAttempts});
}