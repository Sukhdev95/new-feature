import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'testkosh_theme.dart';

import 'saved_questions_screen.dart';

class _RevisionLang {
  final bool isHindi;
  const _RevisionLang(this.isHindi);
  String text({required String hi, required String en}) => isHindi ? hi : en;
}

// Revision Hub: गलत, अनुत्तरित और Saved Questions की एक जगह से तैयारी।
class RevisionScreen extends StatefulWidget {
  const RevisionScreen({super.key});

  @override
  State<RevisionScreen> createState() => _RevisionScreenState();
}

class _RevisionScreenState extends State<RevisionScreen> {
  Color get navy => context.tk.primary;
  Color get pageBackground => context.tk.background;

  late Future<Map<String, dynamic>> revisionFuture;
  String selectedFilter = 'all';
  String? selectedSubjectId;
  String? selectedTopicId;
  bool _isHindi = true;
  double _fontScale = 1.0;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    revisionFuture = loadRevision();
  }

  @override
  void dispose() {
    // Screen बंद होने पर Search Controller dispose करें।
    _searchController.dispose();
    super.dispose();
  }

  // Secure RPC से केवल Logged-in Student की Latest Revision Queue लें।
  Future<Map<String, dynamic>> loadRevision() async {
    final response = await Supabase.instance.client.rpc(
      'get_student_revision_questions',
      params: {
        'p_filter': selectedFilter,
        'p_subject_id': selectedSubjectId,
        'p_topic_id': selectedTopicId,
      },
    );

    return Map<String, dynamic>.from(response as Map);
  }

  Future<void> _reload() async {
    final nextFuture = loadRevision();
    setState(() => revisionFuture = nextFuture);
    await nextFuture;
  }

  Future<Map<String, dynamic>> _recordAnswer(
    String questionId,
    String optionId,
  ) async {
    final response = await Supabase.instance.client.rpc(
      'record_student_revision_answer',
      params: {
        'p_question_id': questionId,
        'p_selected_option_id': optionId,
      },
    );
    return Map<String, dynamic>.from(response as Map);
  }

  @override
  Widget build(BuildContext context) {
    final isHindi = _isHindi;
    final language = _RevisionLang(isHindi);

    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          language.text(hi: 'Revision Hub', en: 'Revision Hub'),
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: language.text(hi: 'अक्षर छोटे करें', en: 'Decrease font size'),
            onPressed: _fontScale <= 0.85
                ? null
                : () => setState(
                      () => _fontScale = (_fontScale - 0.1).clamp(0.85, 1.35),
                    ),
            icon: const Icon(Icons.text_decrease_rounded, size: 20),
          ),
          IconButton(
            tooltip: language.text(hi: 'अक्षर बड़े करें', en: 'Increase font size'),
            onPressed: _fontScale >= 1.35
                ? null
                : () => setState(
                      () => _fontScale = (_fontScale + 0.1).clamp(0.85, 1.35),
                    ),
            icon: const Icon(Icons.text_increase_rounded, size: 20),
          ),
          IconButton(
            tooltip: language.text(hi: 'सेव प्रश्न', en: 'Saved Questions'),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const SavedQuestionsScreen(),
                ),
              );
            },
            icon: const Icon(Icons.bookmarks_outlined),
          ),
          IconButton(
            tooltip: isHindi ? 'Switch to English' : 'हिंदी में देखें',
            onPressed: () {
              setState(() => _isHindi = !_isHindi);
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  duration: const Duration(milliseconds: 1400),
                  content: Text(
                    _isHindi
                        ? 'भाषा हिंदी में बदली गई'
                        : 'Language switched to English',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.translate_rounded),
          ),
        ],
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: revisionFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: navy));
          }

          if (snapshot.hasError) {
            return _errorState(language);
          }

          final data = snapshot.data ?? {};
          final items = List<Map<String, dynamic>>.from(data['items'] ?? []);
          final wrongCount = (data['wrong_count'] as num?)?.toInt() ?? 0;
          final unansweredCount =
              (data['unanswered_count'] as num?)?.toInt() ?? 0;
          final masteredCount =
              (data['mastered_count'] as num?)?.toInt() ?? 0;

          // Subject और Topic विकल्प वर्तमान Queue के वास्तविक Data से बनें।
          final subjectMap = <String, String>{};
          final topicMap = <String, String>{};
          for (final item in items) {
            final subjectId = item['subject_id']?.toString();
            final subjectName = item['subject_name']?.toString();
            final topicId = item['topic_id']?.toString();
            final topicName = item['topic_name']?.toString();
            if (subjectId != null && subjectName != null) {
              subjectMap[subjectId] = subjectName;
            }
            if (topicId != null && topicName != null &&
                (selectedSubjectId == null ||
                    selectedSubjectId == subjectId)) {
              topicMap[topicId] = topicName;
            }
          }

          // Search प्रश्न, विकल्प, Subject और Topic सभी में काम करेगा।
          final searchQuery = _searchController.text.trim().toLowerCase();
          final visibleItems = items.where((item) {
            final subjectMatches = selectedSubjectId == null ||
                item['subject_id']?.toString() == selectedSubjectId;
            final topicMatches = selectedTopicId == null ||
                item['topic_id']?.toString() == selectedTopicId;
            final searchableText = [
              item['question_text_hi'],
              item['question_text_en'],
              item['question_text'],
              item['subject_name'],
              item['topic_name'],
              ...List<Map<String, dynamic>>.from(item['options'] ?? [])
                  .expand((option) => [
                        option['option_text_hi'],
                        option['option_text_en'],
                        option['option_text'],
                      ]),
            ].where((value) => value != null).join(' ').toLowerCase();
            final searchMatches =
                searchQuery.isEmpty || searchableText.contains(searchQuery);
            return subjectMatches && topicMatches && searchMatches;
          }).toList();

          return RefreshIndicator(
            color: navy,
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                _summaryHeader(
                  language,
                  wrongCount: wrongCount,
                  unansweredCount: unansweredCount,
                  masteredCount: masteredCount,
                ),
                const SizedBox(height: 16),
                _filterSelector(language),
                const SizedBox(height: 10),
                _searchField(language),
                const SizedBox(height: 12),
                if (subjectMap.isNotEmpty || topicMap.isNotEmpty)
                  _buildDropdownFilters(
                    language,
                    subjectMap,
                    topicMap,
                  ),
                if (subjectMap.isNotEmpty || topicMap.isNotEmpty)
                  const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        language.text(
                          hi: 'दोहराने के लिए प्रश्न',
                          en: 'Questions to revise',
                        ),
                        style: TextStyle(
                          color: navy,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (selectedFilter != 'all' ||
                        selectedSubjectId != null ||
                        selectedTopicId != null ||
                        _searchController.text.trim().isNotEmpty)
                      TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            selectedFilter = 'all';
                            selectedSubjectId = null;
                            selectedTopicId = null;
                            revisionFuture = loadRevision();
                          });
                        },
                        child: Text(
                          language.text(hi: 'फ़िल्टर साफ करें', en: 'Reset'),
                          style: TextStyle(
                            color: this.context.tk.error,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    Text(
                      '${visibleItems.length} ${language.text(hi: 'प्रश्न', en: 'questions')}',
                      style: TextStyle(
                        color: this.context.tk.textSecondary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (visibleItems.isEmpty)
                  _emptyState(language)
                else
                  ...visibleItems.asMap().entries.map((entry) {
                    return _RevisionQuestionCard(
                      key: ValueKey(entry.value['question_id']),
                      question: entry.value,
                      index: entry.key + 1,
                      isHindi: isHindi,
                      fontScale: _fontScale,
                      onSubmit: _recordAnswer,
                    );
                  }),
                const SizedBox(height: 8),
                _savedQuestionsShortcut(language),
              ],
            ),
          );
        },
      ),
    );
  }

  void _toggleSummaryFilter(String filterKey) {
    setState(() {
      selectedFilter = selectedFilter == filterKey ? 'all' : filterKey;
      selectedSubjectId = null;
      selectedTopicId = null;
      revisionFuture = loadRevision();
    });
  }

  Widget _summaryHeader(
    dynamic language, {
    required int wrongCount,
    required int unansweredCount,
    required int masteredCount,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [navy, context.tk.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            language.text(
              hi: 'अपनी गलतियों से सीखें',
              en: 'Learn from every mistake',
            ),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            language.text(
              hi: 'फ़िल्टर करने के लिए नीचे किसी भी बॉक्स पर टैप करें (दोबारा टैप = सभी प्रश्न)।',
              en: 'Tap any box below to filter questions (tap again for all).',
            ),
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              _summaryMetric(
                wrongCount.toString(),
                language.text(hi: 'गलत', en: 'Wrong'),
                context.tk.errorSoft,
                isSelected: selectedFilter == 'wrong',
                onTap: () => _toggleSummaryFilter('wrong'),
              ),
              _summaryMetric(
                unansweredCount.toString(),
                language.text(hi: 'छोड़े', en: 'Skipped'),
                context.tk.goldSoft,
                isSelected: selectedFilter == 'unanswered',
                onTap: () => _toggleSummaryFilter('unanswered'),
              ),
              _summaryMetric(
                masteredCount.toString(),
                language.text(hi: 'सुधारे', en: 'Improved'),
                context.tk.successSoft,
                isLast: true,
                isSelected: false,
                onTap: selectedFilter == 'all'
                    ? null
                    : () => _toggleSummaryFilter(selectedFilter),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryMetric(
    String value,
    String label,
    Color tint, {
    bool isSelected = false,
    bool isLast = false,
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: Padding(
        padding: EdgeInsets.only(right: isLast ? 0 : 8),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(11),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: isSelected ? 0.25 : 0.12),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: isSelected
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.14),
                  width: isSelected ? 1.6 : 1,
                ),
              ),
              child: Column(
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      color: tint,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight:
                          isSelected ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _filterSelector(dynamic language) {
    final filters = [
      ('all', language.text(hi: 'सभी', en: 'All')),
      ('wrong', language.text(hi: 'गलत उत्तर', en: 'Wrong')),
      ('unanswered', language.text(hi: 'अनुत्तरित', en: 'Unanswered')),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((filter) {
          final selected = selectedFilter == filter.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(filter.$2),
              selected: selected,
              onSelected: (_) {
                setState(() {
                  selectedFilter = filter.$1;
                  selectedSubjectId = null;
                  selectedTopicId = null;
                  revisionFuture = loadRevision();
                });
              },
              selectedColor: context.tk.primarySoft,
              backgroundColor: context.tk.surface,
              labelStyle: TextStyle(
                color: selected ? navy : context.tk.textSecondary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
              side: BorderSide(
                color: selected ? navy : context.tk.border,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // Revision questions को तुरंत खोजने के लिए bilingual Search field।
  Widget _searchField(dynamic language) {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: language.text(
          hi: 'प्रश्न, विषय या टॉपिक खोजें...',
          en: 'Search question, subject or topic...',
        ),
        prefixIcon: Icon(Icons.search_rounded, color: navy),
        suffixIcon: _searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: language.text(hi: 'खाली करें', en: 'Clear search'),
                onPressed: () {
                  _searchController.clear();
                  setState(() {});
                },
                icon: Icon(Icons.close_rounded),
              ),
        filled: true,
        fillColor: context.tk.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: context.tk.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: context.tk.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: navy, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildDropdownFilters(
    dynamic language,
    Map<String, String> subjects,
    Map<String, String> topics,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: context.tk.surface,
        border: Border.all(color: context.tk.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: selectedSubjectId,
              hint: Text(language.text(hi: 'सभी विषय', en: 'All subjects')),
              items: [
                DropdownMenuItem<String>(
                  value: null,
                  child: Text(language.text(hi: 'सभी विषय', en: 'All subjects')),
                ),
                ...subjects.entries.map((entry) => DropdownMenuItem<String>(
                      value: entry.key,
                      child: Text(entry.value, overflow: TextOverflow.ellipsis),
                    )),
              ],
              onChanged: (value) {
                setState(() {
                  selectedSubjectId = value;
                  selectedTopicId = null;
                });
              },
            ),
          ),
          Divider(height: 1),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: selectedTopicId,
              hint: Text(language.text(hi: 'सभी टॉपिक', en: 'All topics')),
              items: [
                DropdownMenuItem<String>(
                  value: null,
                  child: Text(language.text(hi: 'सभी टॉपिक', en: 'All topics')),
                ),
                ...topics.entries.map((entry) => DropdownMenuItem<String>(
                      value: entry.key,
                      child: Text(entry.value, overflow: TextOverflow.ellipsis),
                    )),
              ],
              onChanged: (value) => setState(() => selectedTopicId = value),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(dynamic language) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.tk.border),
      ),
      child: Column(
        children: [
          Icon(Icons.task_alt_rounded, color: context.tk.success, size: 45),
          const SizedBox(height: 10),
          Text(
            language.text(
              hi: 'अभी Revision के लिए कोई प्रश्न नहीं है।',
              en: 'No questions need revision right now.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: navy,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            language.text(
              hi: 'टेस्ट पूरा करने के बाद गलत और छोड़े गए प्रश्न यहाँ दिखाई देंगे।',
              en: 'Incorrect and skipped questions will appear here after you submit a test.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: context.tk.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _errorState(dynamic language) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_off_rounded, color: context.tk.textMuted, size: 48),
            const SizedBox(height: 12),
            Text(
              language.text(
                hi: 'Revision Data लोड नहीं हो सका।',
                en: 'Revision data could not be loaded.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w700, color: navy),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _reload,
              icon: Icon(Icons.refresh_rounded),
              label: Text(language.text(hi: 'दोबारा प्रयास', en: 'Retry')),
              style: ElevatedButton.styleFrom(
                backgroundColor: navy,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _savedQuestionsShortcut(dynamic language) {
    return OutlinedButton.icon(
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SavedQuestionsScreen()),
        );
      },
      icon: Icon(Icons.bookmarks_outlined),
      label: Text(language.text(
        hi: 'मेरे Saved Questions खोलें',
        en: 'Open my Saved Questions',
      )),
      style: OutlinedButton.styleFrom(
        foregroundColor: navy,
        side: BorderSide(color: navy),
        padding: const EdgeInsets.symmetric(vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

// प्रत्येक Revision Question का अपना Selection और Answer Result State।
class _RevisionQuestionCard extends StatefulWidget {
  final Map<String, dynamic> question;
  final int index;
  final bool isHindi;
  final double fontScale;
  final Future<Map<String, dynamic>> Function(String, String) onSubmit;

  const _RevisionQuestionCard({
    super.key,
    required this.question,
    required this.index,
    required this.isHindi,
    this.fontScale = 1.0,
    required this.onSubmit,
  });

  @override
  State<_RevisionQuestionCard> createState() => _RevisionQuestionCardState();
}

class _RevisionQuestionCardState extends State<_RevisionQuestionCard> {
  Color get navy => context.tk.primary;
  String? selectedOptionId;
  Map<String, dynamic>? answerResult;
  bool isSubmitting = false;
  String? submitError;

  String _text(
    Map<String, dynamic> data, {
    String hi = 'option_text_hi',
    String en = 'option_text_en',
    String fallback = 'option_text',
  }) {
    final preferred = data[widget.isHindi ? hi : en]?.toString().trim();
    if (preferred != null && preferred.isNotEmpty) return preferred;
    final secondary = data[widget.isHindi ? en : hi]?.toString().trim();
    if (secondary != null && secondary.isNotEmpty) return secondary;
    return data[fallback]?.toString() ?? '';
  }

  Future<void> _checkAnswer() async {
    if (selectedOptionId == null || isSubmitting) return;

    setState(() {
      isSubmitting = true;
      submitError = null;
    });

    try {
      final result = await widget.onSubmit(
        widget.question['question_id'].toString(),
        selectedOptionId!,
      );
      if (!mounted) return;
      setState(() => answerResult = result);
    } catch (error) {
      debugPrint('REVISION CHECK ERROR: $error');
      if (!mounted) return;
      setState(() {
        submitError = widget.isHindi
            ? 'उत्तर जाँचा नहीं जा सका। कृपया Internet जाँचकर पुनः प्रयास करें।'
            : 'Could not check your answer. Please check your connection and retry.';
      });
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final question = widget.question;
    final options = List<Map<String, dynamic>>.from(question['options'] ?? []);
    final result = answerResult;
    final correctId = result?['correct_option_id']?.toString();
    final isCorrect = result?['is_correct'] == true;
    // Explanation केवल Answer Check RPC से आए Result के बाद दिखाएँ।
    final explanation = result == null
        ? ''
        : _text(
            result,
            hi: 'explanation_text_hi',
            en: 'explanation_text_en',
            fallback: 'explanation_text',
          );
    final questionText = _text(
      question,
      hi: 'question_text_hi',
      en: 'question_text_en',
      fallback: 'question_text',
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: this.context.tk.border),
        boxShadow: [
          BoxShadow(
            color: navy.withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  color: this.context.tk.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  widget.isHindi ? 'प्रश्न ${widget.index}' : 'Question ${widget.index}',
                  style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 11),
                ),
              ),
              const Spacer(),
              if (question['revision_status'] == 'unanswered')
                _statusPill(
                  widget.isHindi ? 'छोड़ा गया' : 'Skipped',
                  this.context.tk.warning,
                )
              else
                _statusPill(
                  widget.isHindi ? 'गलत उत्तर' : 'Incorrect',
                  this.context.tk.error,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            questionText,
            style: TextStyle(
              color: this.context.tk.textPrimary,
              fontSize: 14 * widget.fontScale,
              height: 1.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          if ((question['subject_name'] ?? '').toString().isNotEmpty ||
              (question['topic_name'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              [
                question['subject_name'],
                question['topic_name'],
              ].where((value) => value != null && value.toString().isNotEmpty).join(' • '),
              style: TextStyle(color: this.context.tk.textSecondary, fontSize: 11),
            ),
          ],
          const SizedBox(height: 12),
          ...options.map((option) {
            final optionId = option['id'].toString();
            final selected = selectedOptionId == optionId;
            final isAnswer = result != null && correctId == optionId;
            final isWrongSelection = result != null && selected && !isCorrect;
            Color border = this.context.tk.border;
            Color fill = this.context.tk.surfaceSoft;
            if (isAnswer) {
              border = this.context.tk.success;
              fill = this.context.tk.successSoft;
            } else if (isWrongSelection) {
              border = this.context.tk.error;
              fill = this.context.tk.errorSoft;
            } else if (selected) {
              border = navy;
              fill = this.context.tk.primarySoft;
            }

            return InkWell(
              onTap: result == null && !isSubmitting
                  ? () => setState(() => selectedOptionId = optionId)
                  : null,
              borderRadius: BorderRadius.circular(11),
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 7),
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
                decoration: BoxDecoration(
                  color: fill,
                  border: Border.all(color: border, width: selected || isAnswer ? 1.4 : 1),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Row(
                  children: [
                    Icon(
                      isAnswer
                          ? Icons.check_circle_rounded
                          : isWrongSelection
                              ? Icons.cancel_rounded
                              : selected
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_unchecked_rounded,
                      color: isAnswer
                          ? this.context.tk.success
                          : isWrongSelection
                              ? this.context.tk.error
                              : selected
                                  ? navy
                                  : this.context.tk.textMuted,
                      size: 19,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        _text(option),
                        style: TextStyle(
                          color: this.context.tk.textPrimary,
                          fontSize: 13 * widget.fontScale,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          if (submitError != null) ...[
            const SizedBox(height: 4),
            Text(
              widget.isHindi ? 'उत्तर जाँच नहीं सका। दोबारा प्रयास करें।' : 'Could not check the answer. Please try again.',
              style: TextStyle(color: this.context.tk.error, fontSize: 11),
            ),
          ],
          if (result == null) ...[
            const SizedBox(height: 5),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: selectedOptionId == null || isSubmitting ? null : _checkAnswer,
                style: ElevatedButton.styleFrom(
                  backgroundColor: navy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: isSubmitting
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(widget.isHindi ? 'उत्तर जाँचें' : 'Check Answer'),
              ),
            ),
          ] else ...[
            const SizedBox(height: 9),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: isCorrect ? this.context.tk.successSoft : this.context.tk.goldSoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                children: [
                  Icon(
                    isCorrect ? Icons.verified_rounded : Icons.info_outline_rounded,
                    color: isCorrect ? this.context.tk.success : this.context.tk.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isCorrect
                          ? (widget.isHindi ? 'सही उत्तर! आपने सुधार किया।' : 'Correct! You improved.')
                          : (widget.isHindi ? 'अभी सही नहीं। सही उत्तर हरे रंग में है।' : 'Not quite. The correct answer is highlighted in green.'),
                      style: TextStyle(
                        color: isCorrect ? this.context.tk.success : this.context.tk.warning,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (explanation.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                widget.isHindi ? 'व्याख्या' : 'Explanation',
                style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                explanation,
                style: TextStyle(color: this.context.tk.textSecondary, fontSize: 12, height: 1.5),
              ),
            ],
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${widget.isHindi ? 'अभ्यास' : 'Practised'}: ${result['practice_count'] ?? 0}  •  ${widget.isHindi ? 'सही' : 'Correct'}: ${result['correct_count'] ?? 0}',
                    style: TextStyle(color: this.context.tk.textSecondary, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    answerResult = null;
                    selectedOptionId = null;
                    submitError = null;
                  }),
                  child: Text(widget.isHindi ? 'फिर अभ्यास करें' : 'Try Again'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusPill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 10),
      ),
    );
  }
}