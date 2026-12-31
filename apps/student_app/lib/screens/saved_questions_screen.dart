import 'package:material_ui/material_ui.dart';
import 'testkosh_theme.dart';

import '../services/bookmark_service.dart';

class _SavedLang {
  final bool isHindi;
  const _SavedLang(this.isHindi);
  String text({required String hi, required String en}) => isHindi ? hi : en;
}

// विद्यार्थी के Saved Questions को व्यवस्थित रूप से दिखाने वाली Screen।
class SavedQuestionsScreen extends StatefulWidget {
  const SavedQuestionsScreen({super.key});

  @override
  State<SavedQuestionsScreen> createState() => _SavedQuestionsScreenState();
}

class _SavedQuestionsScreenState extends State<SavedQuestionsScreen> {
  Color get navy => context.tk.primary;
  Color get pageBackground => context.tk.background;

  final BookmarkService _bookmarkService = BookmarkService();
  final TextEditingController searchController = TextEditingController();

  late Future<List<Map<String, dynamic>>> savedQuestionsFuture;
  String searchQuery = '';
  String selectedSubjectId = 'all';
  String selectedTopicId = 'all';
  String selectedOrigin = 'all'; // all | pyq | practice
  String sortOrder = 'newest'; // newest | oldest
  bool _isHindi = true;
  double _fontScale = 1.0;
  final Set<String> removingQuestionIds = {};
  final Map<String, String> selectedOptions = {};
  final Map<String, Map<String, dynamic>> checkedResults = {};
  final Set<String> revealedQuestionIds = {};
  final Set<String> checkingQuestionIds = {};

  @override
  void initState() {
    super.initState();
    savedQuestionsFuture = _bookmarkService.getSavedQuestions();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  String _localized(Map<String, dynamic> data, _SavedLang language,
      String hindiKey, String englishKey, String fallbackKey) {
    final preferred =
        data[language.isHindi ? hindiKey : englishKey]?.toString().trim();
    if (preferred != null && preferred.isNotEmpty) return preferred;
    final secondary =
        data[language.isHindi ? englishKey : hindiKey]?.toString().trim();
    if (secondary != null && secondary.isNotEmpty) return secondary;
    return (data[fallbackKey] ?? '').toString();
  }

  Future<void> _refreshQuestions() async {
    final nextFuture = _bookmarkService.getSavedQuestions();
    setState(() { savedQuestionsFuture = nextFuture; });
    await nextFuture;
  }

  Future<void> _removeQuestion(String id, _SavedLang language) async {
    if (removingQuestionIds.contains(id)) return;
    setState(() => removingQuestionIds.add(id));
    try {
      await _bookmarkService.removeBookmark(id);
      if (!mounted) return;
      setState(() {
        removingQuestionIds.remove(id);
        savedQuestionsFuture = _bookmarkService.getSavedQuestions();
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(language.text(
          hi: 'प्रश्न Saved Questions से हटा दिया गया।',
          en: 'Question removed from Saved Questions.',
        )),
      ));
    } catch (_) {
      if (!mounted) return;
      setState(() => removingQuestionIds.remove(id));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(language.text(
          hi: 'प्रश्न हटाया नहीं जा सका। दोबारा प्रयास करें।',
          en: 'Could not remove the question. Please try again.',
        )),
      ));
    }
  }

  Future<void> _checkAnswer(String questionId, _SavedLang language) async {
    final selectedId = selectedOptions[questionId];
    if (selectedId == null || checkingQuestionIds.contains(questionId)) return;

    setState(() => checkingQuestionIds.add(questionId));
    try {
      final result = await _bookmarkService.checkSavedQuestionAnswer(
        questionId,
        selectedId,
      );
      if (!mounted) return;
      setState(() {
        checkedResults[questionId] = result;
        revealedQuestionIds.add(questionId);
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(language.text(
          hi: 'उत्तर की जाँच नहीं हो सकी। कृपया दोबारा प्रयास करें।',
          en: 'Could not verify the answer. Please try again.',
        )),
      ));
    } finally {
      if (mounted) {
        setState(() => checkingQuestionIds.remove(questionId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = _SavedLang(_isHindi);
    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(language.text(hi: 'Saved Questions', en: 'Saved Questions'),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        actions: [
          if (selectedOptions.isNotEmpty || revealedQuestionIds.isNotEmpty)
            IconButton(
              tooltip: language.text(
                hi: 'अभ्यास रीसेट करें',
                en: 'Reset Practice',
              ),
              onPressed: () {
                setState(() {
                  selectedOptions.clear();
                  checkedResults.clear();
                  revealedQuestionIds.clear();
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    duration: const Duration(seconds: 2),
                    content: Text(
                      language.text(
                        hi: 'अभ्यास रीसेट हो गया — अब दोबारा हल करें।',
                        en: 'Practice reset — you can re-attempt all saved questions.',
                      ),
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.replay_rounded),
            ),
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
            tooltip: _isHindi ? 'Switch to English' : 'हिंदी में देखें',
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
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: savedQuestionsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: navy));
          }
          if (snapshot.hasError) return _errorState(language);

          final questions = snapshot.data ?? [];
          if (questions.isEmpty) return _emptyState(language, firstSave: true);

          final subjects = <String, String>{};
          final topics = <String, String>{};
          for (final q in questions) {
            final sid = q['subject_id']?.toString();
            final tid = q['topic_id']?.toString();
            final sname = q['subject_name']?.toString() ?? '';
            final tname = q['topic_name']?.toString() ?? '';
            if (sid != null && sname.isNotEmpty) subjects[sid] = sname;
            if (tid != null && tname.isNotEmpty &&
                (selectedSubjectId == 'all' || selectedSubjectId == sid)) {
              topics[tid] = tname;
            }
          }

          final query = searchQuery.trim().toLowerCase();
          final visible = questions.where((q) {
            final subjectMatch = selectedSubjectId == 'all' ||
                q['subject_id']?.toString() == selectedSubjectId;
            final topicMatch = selectedTopicId == 'all' ||
                q['topic_id']?.toString() == selectedTopicId;
            final originVal = (q['question_origin'] ?? '').toString().toLowerCase();
            final originMatch = selectedOrigin == 'all' ||
                (selectedOrigin == 'pyq' && originVal == 'pyq') ||
                (selectedOrigin == 'practice' && originVal != 'pyq');
            final options = List<Map<String, dynamic>>.from(q['question_options'] ?? []);
            final searchable = [
              q['question_text'], q['question_text_hi'], q['question_text_en'],
              q['subject_name'], q['topic_name'], q['original_exam_name'],
              q['original_exam_year'],
              ...options.expand((o) => [o['option_text'], o['option_text_hi'], o['option_text_en']]),
            ].whereType<Object>().join(' ').toLowerCase();
            return subjectMatch &&
                topicMatch &&
                originMatch &&
                (query.isEmpty || searchable.contains(query));
          }).toList();

          if (sortOrder == 'oldest') {
            visible.sort((a, b) => (a['saved_at']?.toString() ?? '')
                .compareTo(b['saved_at']?.toString() ?? ''));
          }

          return RefreshIndicator(
            color: navy,
            onRefresh: _refreshQuestions,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                _summaryCard(language, questions.length),
                const SizedBox(height: 14),
                _searchField(language),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _savedChip(
                        label: language.text(hi: 'सभी', en: 'All'),
                        selected: selectedOrigin == 'all',
                        onTap: () => setState(() => selectedOrigin = 'all'),
                      ),
                      const SizedBox(width: 7),
                      _savedChip(
                        label: 'PYQ',
                        selected: selectedOrigin == 'pyq',
                        onTap: () => setState(() => selectedOrigin = 'pyq'),
                      ),
                      const SizedBox(width: 7),
                      _savedChip(
                        label: language.text(hi: 'अभ्यास', en: 'Practice'),
                        selected: selectedOrigin == 'practice',
                        onTap: () => setState(() => selectedOrigin = 'practice'),
                      ),
                      const SizedBox(width: 7),
                      _savedChip(
                        label: sortOrder == 'newest'
                            ? language.text(hi: 'नए पहले', en: 'Newest First')
                            : language.text(hi: 'पुराने पहले', en: 'Oldest First'),
                        selected: sortOrder == 'oldest',
                        onTap: () => setState(() =>
                            sortOrder = sortOrder == 'newest' ? 'oldest' : 'newest'),
                      ),
                      if (searchQuery.trim().isNotEmpty ||
                          selectedSubjectId != 'all' ||
                          selectedTopicId != 'all' ||
                          selectedOrigin != 'all' ||
                          sortOrder != 'newest') ...[
                        const SizedBox(width: 7),
                        ActionChip(
                          avatar: Icon(
                            Icons.clear_all_rounded,
                            size: 16,
                            color: this.context.tk.error,
                          ),
                          label: Text(
                            language.text(hi: 'साफ करें', en: 'Reset'),
                            style: TextStyle(
                              color: this.context.tk.error,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: () {
                            searchController.clear();
                            setState(() {
                              searchQuery = '';
                              selectedSubjectId = 'all';
                              selectedTopicId = 'all';
                              selectedOrigin = 'all';
                              sortOrder = 'newest';
                            });
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                if (subjects.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _filterDropdown(language, language.text(
                    hi: 'विषय चुनें', en: 'Filter by Subject',
                  ), selectedSubjectId, subjects, (value) {
                    setState(() {
                      selectedSubjectId = value ?? 'all';
                      selectedTopicId = 'all';
                    });
                  }),
                ],
                if (topics.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _filterDropdown(language, language.text(
                    hi: 'टॉपिक चुनें', en: 'Filter by Topic',
                  ), selectedTopicId, topics,
                      (value) => setState(() => selectedTopicId = value ?? 'all')),
                ],
                const SizedBox(height: 17),
                Row(children: [
                  Expanded(child: Text(
                    language.text(hi: 'आपके सेव किए प्रश्न', en: 'Your Saved Questions'),
                    style: TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w800),
                  )),
                  Text('${visible.length} / ${questions.length}',
                    style: TextStyle(color: this.context.tk.textSecondary, fontWeight: FontWeight.w700, fontSize: 12)),
                ]),
                const SizedBox(height: 10),
                if (visible.isEmpty)
                  _emptyState(language, firstSave: false)
                else
                  ...visible.asMap().entries.map((entry) => _questionCard(
                    entry.value, entry.key + 1, language,
                  )),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _summaryCard(_SavedLang language, int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [navy, context.tk.primary],
          begin: Alignment.topLeft, end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(children: [
        Container(
          height: 40, width: 40,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.bookmark_rounded, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 11),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(language.text(hi: 'आपकी Saved Collection', en: 'Your Saved Collection'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 3),
            Text(language.text(
              hi: 'महत्वपूर्ण प्रश्नों को एक जगह दोहराएँ।',
              en: 'Keep important questions together for revision.',
            ), style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ],
        )),
        const SizedBox(width: 8),
        Column(children: [
          Text('$count', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 21)),
          Text(language.text(hi: 'प्रश्न', en: 'Saved'),
            style: const TextStyle(color: Colors.white70, fontSize: 10)),
        ]),
      ]),
    );
  }

  Widget _searchField(_SavedLang language) {
    return TextField(
      controller: searchController,
      onChanged: (value) => setState(() => searchQuery = value),
      decoration: InputDecoration(
        hintText: language.text(hi: 'प्रश्न या विकल्प खोजें...', en: 'Search question or option...'),
        prefixIcon: Icon(Icons.search_rounded, color: navy),
        suffixIcon: searchQuery.isEmpty ? null : IconButton(
          tooltip: language.text(hi: 'साफ करें', en: 'Clear'),
          onPressed: () {
            searchController.clear();
            setState(() => searchQuery = '');
          },
          icon: Icon(Icons.close_rounded),
        ),
        filled: true, fillColor: context.tk.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: context.tk.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: context.tk.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: navy, width: 1.4)),
      ),
    );
  }

  Widget _filterDropdown(_SavedLang language, String label, String value,
      Map<String, String> entries, ValueChanged<String?> onChanged) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label, filled: true, fillColor: context.tk.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: context.tk.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: context.tk.border)),
      ),
      items: [
        DropdownMenuItem(value: 'all', child: Text(language.text(hi: 'सभी', en: 'All'))),
        ...entries.entries.map((entry) => DropdownMenuItem(
          value: entry.key, child: Text(entry.value, overflow: TextOverflow.ellipsis),
        )),
      ],
      onChanged: onChanged,
    );
  }

  Widget _questionCard(Map<String, dynamic> q, int index, _SavedLang language) {
    final id = q['id'].toString();
    final options = List<Map<String, dynamic>>.from(q['question_options'] ?? []);
    final text = _localized(q, language, 'question_text_hi', 'question_text_en', 'question_text');
    final subject = q['subject_name']?.toString() ?? '';
    final topic = q['topic_name']?.toString() ?? '';
    final removing = removingQuestionIds.contains(id);

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      decoration: BoxDecoration(
        color: context.tk.surface, borderRadius: BorderRadius.circular(15),
        border: Border.all(color: context.tk.border),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: ValueKey(id),
          tilePadding: const EdgeInsets.fromLTRB(14, 5, 10, 5),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          leading: Container(
            height: 36, width: 36, alignment: Alignment.center,
            decoration: BoxDecoration(color: context.tk.primarySoft,
              borderRadius: BorderRadius.circular(10)),
            child: Text('$index', style: TextStyle(color: navy, fontWeight: FontWeight.w800)),
          ),
          title: Text(text, maxLines: 4, overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.tk.textPrimary, fontWeight: FontWeight.w700, fontSize: 13.5 * _fontScale, height: 1.45)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 6, runSpacing: 5, children: [
              if (subject.isNotEmpty) _infoPill(subject),
              if (topic.isNotEmpty) _infoPill(topic),
              _infoPill('${q['marks'] ?? 0} ${language.text(hi: 'अंक', en: 'marks')}'),
            ]),
          ),
          children: [
            Divider(height: 10, color: context.tk.border),
            Row(
              children: [
                Expanded(
                  child: Text(
                    language.text(
                      hi: 'विकल्प (उत्तर जाँचने के लिए चुनें)',
                      en: 'Options (tap to practice)',
                    ),
                    style: TextStyle(
                      color: navy,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (q['correct_option_id'] != null)
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        if (revealedQuestionIds.contains(id)) {
                          revealedQuestionIds.remove(id);
                        } else {
                          revealedQuestionIds.add(id);
                        }
                      });
                    },
                    icon: Icon(
                      revealedQuestionIds.contains(id)
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 16,
                    ),
                    label: Text(
                      revealedQuestionIds.contains(id)
                          ? language.text(hi: 'उत्तर छिपाएँ', en: 'Hide Answer')
                          : language.text(hi: 'उत्तर देखें', en: 'Show Answer'),
                      style: const TextStyle(fontSize: 12),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: navy,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (options.isEmpty)
              Text(
                language.text(
                  hi: 'इस प्रश्न के विकल्प उपलब्ध नहीं हैं।',
                  en: 'Options are not available for this question.',
                ),
                style: TextStyle(color: context.tk.textSecondary, fontSize: 12),
              )
            else ...[
              ...options.asMap().entries.map((entry) {
                final option = entry.value;
                final optionId = option['id']?.toString() ?? '';
                final optionText = _localized(
                  option,
                  language,
                  'option_text_hi',
                  'option_text_en',
                  'option_text',
                );
                final result = checkedResults[id];
                final isRevealed =
                    revealedQuestionIds.contains(id) || result != null;
                final correctOptionId =
                    (result?['correct_option_id'] ?? q['correct_option_id'])
                        ?.toString();
                final isSelected = selectedOptions[id] == optionId;
                final isCorrectOption =
                    isRevealed &&
                    correctOptionId != null &&
                    optionId == correctOptionId;
                final isWrongSelected =
                    isRevealed && isSelected && !isCorrectOption;

                Color bgColor = context.tk.surfaceSoft;
                Color borderColor = context.tk.border;
                IconData? statusIcon;
                Color? statusColor;

                if (isCorrectOption) {
                  bgColor = context.tk.successSoft;
                  borderColor = context.tk.success;
                  statusIcon = Icons.check_circle_rounded;
                  statusColor = context.tk.success;
                } else if (isWrongSelected) {
                  bgColor = context.tk.errorSoft;
                  borderColor = context.tk.error;
                  statusIcon = Icons.cancel_rounded;
                  statusColor = context.tk.error;
                } else if (isSelected) {
                  bgColor = context.tk.primarySoft;
                  borderColor = navy;
                }

                return InkWell(
                  onTap: isRevealed
                      ? null
                      : () => setState(() => selectedOptions[id] = optionId),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 7),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: bgColor,
                      border: Border.all(
                        color: borderColor,
                        width: (isSelected || isCorrectOption || isWrongSelected)
                            ? 1.4
                            : 1,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${String.fromCharCode(65 + entry.key)}.',
                          style: TextStyle(
                            color: statusColor ?? navy,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            optionText,
                            style: TextStyle(
                              color: context.tk.textPrimary,
                              fontSize: 12.5 * _fontScale,
                              height: 1.4,
                            ),
                          ),
                        ),
                        if (statusIcon != null) ...[
                          const SizedBox(width: 6),
                          Icon(statusIcon, color: statusColor, size: 18),
                        ],
                      ],
                    ),
                  ),
                );
              }),
              if (checkedResults[id] == null &&
                  !revealedQuestionIds.contains(id))
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 6),
                    child: ElevatedButton.icon(
                      onPressed: (selectedOptions[id] == null ||
                              checkingQuestionIds.contains(id))
                          ? null
                          : () => _checkAnswer(id, language),
                      icon: checkingQuestionIds.contains(id)
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.fact_check_outlined, size: 16),
                      label: Text(
                        language.text(hi: 'उत्तर जाँचें', en: 'Check Answer'),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: navy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ),
              Builder(
                builder: (context) {
                  final result = checkedResults[id];
                  final isRevealed =
                      revealedQuestionIds.contains(id) || result != null;
                  if (!isRevealed) return const SizedBox.shrink();

                  final explanationSource = result ?? q;
                  final explanation = _localized(
                    explanationSource,
                    language,
                    'explanation_text_hi',
                    'explanation_text_en',
                    'explanation_text',
                  ).trim();

                  if (explanation.isEmpty) return const SizedBox.shrink();

                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 6, bottom: 6),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.tk.goldSoft,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: context.tk.warning.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.lightbulb_outline_rounded,
                              color: context.tk.warning,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              language.text(hi: 'व्याख्या', en: 'Explanation'),
                              style: TextStyle(
                                color: navy,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          explanation,
                          style: TextStyle(
                            color: context.tk.textSecondary,
                            fontSize: 12.5 * _fontScale,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 5),
            Row(children: [
              Expanded(child: Text(_savedDate(q['saved_at'], language),
                style: TextStyle(color: context.tk.textMuted, fontSize: 10))),
              TextButton.icon(
                onPressed: removing ? null : () => _removeQuestion(id, language),
                icon: removing
                    ? const SizedBox(height: 14, width: 14,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(Icons.bookmark_remove_outlined, size: 17),
                label: Text(language.text(hi: 'हटाएँ', en: 'Remove')),
                style: TextButton.styleFrom(foregroundColor: context.tk.error),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _infoPill(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(color: context.tk.border,
      borderRadius: BorderRadius.circular(20)),
    child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
      style: TextStyle(color: context.tk.textSecondary, fontSize: 10, fontWeight: FontWeight.w600)),
  );

  String _savedDate(dynamic value, _SavedLang language) {
    if (value == null) return '';
    final date = DateTime.tryParse(value.toString())?.toLocal();
    if (date == null) return '';
    const hi = ['जनवरी','फरवरी','मार्च','अप्रैल','मई','जून','जुलाई','अगस्त','सितंबर','अक्टूबर','नवंबर','दिसंबर'];
    const en = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    final month = language.isHindi ? hi[date.month - 1] : en[date.month - 1];
    return language.text(
      hi: 'सेव किया: ${date.day} $month ${date.year}',
      en: 'Saved: ${date.day} $month ${date.year}',
    );
  }

  Widget _errorState(_SavedLang language) => Center(
    child: Padding(
      padding: const EdgeInsets.all(26),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.cloud_off_rounded, color: context.tk.textMuted, size: 48),
        const SizedBox(height: 12),
        Text(language.text(hi: 'Saved Questions लोड नहीं हो सके।',
          en: 'Could not load Saved Questions.'), textAlign: TextAlign.center,
          style: TextStyle(color: context.tk.textPrimary, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: _refreshQuestions, icon: Icon(Icons.refresh_rounded),
          label: Text(language.text(hi: 'दोबारा प्रयास करें', en: 'Try Again')),
          style: ElevatedButton.styleFrom(backgroundColor: navy, foregroundColor: Colors.white),
        ),
      ]),
    ),
  );

  Widget _emptyState(_SavedLang language, {required bool firstSave}) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
      decoration: BoxDecoration(color: context.tk.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.tk.border)),
      child: Column(children: [
        Icon(firstSave ? Icons.bookmarks_outlined : Icons.search_off_rounded,
          size: 48, color: context.tk.textMuted),
        const SizedBox(height: 12),
        Text(firstSave
          ? language.text(hi: 'अभी कोई प्रश्न सेव नहीं है', en: 'No questions saved yet')
          : language.text(hi: 'कोई प्रश्न नहीं मिला', en: 'No matching questions'),
          style: TextStyle(color: context.tk.textPrimary, fontWeight: FontWeight.w800, fontSize: 15)),
        const SizedBox(height: 6),
        Text(firstSave
          ? language.text(hi: 'किसी Test में Bookmark दबाएँ। वह प्रश्न यहाँ दिखाई देगा।',
              en: 'Bookmark a question during a test and it will appear here.')
          : language.text(hi: 'Search या Filters बदलकर फिर प्रयास करें।',
              en: 'Try changing your search or filters.'),
          textAlign: TextAlign.center,
          style: TextStyle(color: context.tk.textSecondary, fontSize: 12, height: 1.5)),
        if (!firstSave) ...[
          const SizedBox(height: 12),
          TextButton(
            onPressed: () {
              searchController.clear();
              setState(() {
                searchQuery = '';
                selectedSubjectId = 'all';
                selectedTopicId = 'all';
                selectedOrigin = 'all';
                sortOrder = 'newest';
              });
            },
            child: Text(language.text(hi: 'सभी Filters हटाएँ', en: 'Clear all filters')),
          ),
        ],
      ]),
    );
  }

  Widget _savedChip({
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
      side: BorderSide(color: selected ? navy : context.tk.border),
      labelStyle: TextStyle(
        color: selected ? navy : context.tk.textSecondary,
        fontSize: 12,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );
  }
}