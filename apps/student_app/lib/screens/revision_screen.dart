import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'testkosh_theme.dart';

import 'saved_questions_screen.dart';
import '../widgets/report_question_sheet.dart';

part 'revision/revision_question_card.dart';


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
  Map<String, dynamic>? _cachedData;
  final Map<String, Map<String, dynamic>> _sessionImprovedItems = {};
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

  // Secure RPC से केवल Logged-in Student की पूरी Revision Queue एक बार लाएँ
  // ताकि Hero Box / Filter बदलने पर स्क्रीन सफेद (refresh/flash) न हो।
  Future<Map<String, dynamic>> loadRevision() async {
    final response = await Supabase.instance.client.rpc(
      'get_student_revision_questions',
      params: {
        'p_filter': 'all',
        'p_subject_id': null,
        'p_topic_id': null,
      },
    );

    final parsed = Map<String, dynamic>.from(response as Map);
    _cachedData = parsed;
    return parsed;
  }

  Future<void> _reload() async {
    final nextFuture = loadRevision();
    setState(() {
      revisionFuture = nextFuture;
    });
    final fresh = await nextFuture;
    if (!mounted) return;
    // Server से नया डेटा आने के बाद ही केवल वही items हटाएँ जो server पर भी mastered हैं।
    final serverMasteredIds = <String>{
      for (final item in List<Map<String, dynamic>>.from(fresh['mastered_items'] ?? []))
        if ((item['question_id']?.toString() ?? '').isNotEmpty)
          item['question_id'].toString(),
      for (final item in List<Map<String, dynamic>>.from(fresh['items'] ?? []))
        if (item['revision_status'] == 'mastered' &&
            (item['question_id']?.toString() ?? '').isNotEmpty)
          item['question_id'].toString(),
    };
    setState(() {
      _sessionImprovedItems.removeWhere((id, _) => serverMasteredIds.contains(id));
    });
  }

  void _markSessionImproved(Map<String, dynamic> question) {
    final qId = question['question_id']?.toString() ?? '';
    if (qId.isEmpty || _sessionImprovedItems.containsKey(qId)) return;
    final updated = Map<String, dynamic>.from(question);
    updated['revision_status'] = 'mastered';
    setState(() {
      _sessionImprovedItems[qId] = updated;
    });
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
          if (snapshot.connectionState == ConnectionState.waiting &&
              _cachedData == null) {
            return Center(child: CircularProgressIndicator(color: navy));
          }

          if (snapshot.hasError && _cachedData == null) {
            return _errorState(language);
          }

          final data = snapshot.data ?? _cachedData ?? {};
          final allItems = List<Map<String, dynamic>>.from(data['items'] ?? []);
          final serverMasteredItems =
              List<Map<String, dynamic>>.from(data['mastered_items'] ?? []);
          final serverWrongIds = allItems
              .where((item) =>
                  item['revision_status'] != 'unanswered' &&
                  item['revision_status'] != 'mastered')
              .map((item) => item['question_id']?.toString() ?? '')
              .toSet();
          final serverUnansweredIds = allItems
              .where((item) => item['revision_status'] == 'unanswered')
              .map((item) => item['question_id']?.toString() ?? '')
              .toSet();
          final improvedFromWrong =
              _sessionImprovedItems.keys.where(serverWrongIds.contains).length;
          final improvedFromUnanswered = _sessionImprovedItems.keys
              .where(serverUnansweredIds.contains)
              .length;
          final serverMasteredIds = <String>{
            for (final item in serverMasteredItems)
              if ((item['question_id']?.toString() ?? '').isNotEmpty)
                item['question_id'].toString(),
            for (final item in allItems)
              if (item['revision_status'] == 'mastered' &&
                  (item['question_id']?.toString() ?? '').isNotEmpty)
                item['question_id'].toString(),
          };
          final extraImprovedCount = _sessionImprovedItems.keys
              .where((id) => !serverMasteredIds.contains(id))
              .length;

          final rawWrongCount = (data['wrong_count'] as num?)?.toInt() ?? 0;
          final rawUnansweredCount =
              (data['unanswered_count'] as num?)?.toInt() ?? 0;
          final wrongCount = (rawWrongCount - improvedFromWrong).clamp(0, rawWrongCount);
          final unansweredCount = (rawUnansweredCount - improvedFromUnanswered)
              .clamp(0, rawUnansweredCount);
          final baseMasteredCount =
              (data['mastered_count'] as num?)?.toInt() ?? 0;
          final masteredCount = baseMasteredCount + extraImprovedCount;

          // चुने हुए Hero / Chip Filter के अनुसार तुरंत (बिना Network Reload) प्रश्न छाँटें।
          final List<Map<String, dynamic>> items;
          if (selectedFilter == 'wrong') {
            items = allItems
                .where((item) {
                  final id = item['question_id']?.toString() ?? '';
                  return item['revision_status'] != 'unanswered' &&
                      item['revision_status'] != 'mastered' &&
                      !_sessionImprovedItems.containsKey(id);
                })
                .toList();
          } else if (selectedFilter == 'unanswered') {
            items = allItems
                .where((item) {
                  final id = item['question_id']?.toString() ?? '';
                  return item['revision_status'] == 'unanswered' &&
                      !_sessionImprovedItems.containsKey(id);
                })
                .toList();
          } else if (selectedFilter == 'mastered') {
            final combined = <String, Map<String, dynamic>>{};
            for (final item in serverMasteredItems) {
              final id = item['question_id']?.toString() ?? '';
              if (id.isNotEmpty) combined[id] = item;
            }
            for (final item in allItems) {
              if (item['revision_status'] == 'mastered') {
                final id = item['question_id']?.toString() ?? '';
                if (id.isNotEmpty) combined[id] = item;
              }
            }
            for (final entry in _sessionImprovedItems.entries) {
              combined[entry.key] = entry.value;
            }
            items = combined.values.toList();
          } else {
            items = allItems.map((item) {
              final id = item['question_id']?.toString() ?? '';
              return _sessionImprovedItems[id] ?? item;
            }).toList();
          }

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

          final sectionTitle = switch (selectedFilter) {
            'wrong' => language.text(hi: 'गलत उत्तर वाले प्रश्न', en: 'Wrong Questions'),
            'unanswered' => language.text(hi: 'छोड़े गए प्रश्न', en: 'Skipped Questions'),
            'mastered' => language.text(hi: 'सुधारे गए प्रश्न', en: 'Improved Questions'),
            _ => language.text(hi: 'दोहराने के लिए प्रश्न', en: 'Questions to revise'),
          };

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
                        sectionTitle,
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
                if (visibleItems.isEmpty && selectedFilter == 'mastered' && searchQuery.isEmpty)
                  _improvedSummaryCard(language, masteredCount)
                else if (visibleItems.isEmpty)
                  _emptyState(language)
                else
                  ...visibleItems.asMap().entries.map((entry) {
                    final qId = entry.value['question_id']?.toString() ?? '';
                    return _RevisionQuestionCard(
                      key: ValueKey(qId),
                      question: entry.value,
                      index: entry.key + 1,
                      isHindi: isHindi,
                      fontScale: _fontScale,
                      isImproved: _sessionImprovedItems.containsKey(qId) ||
                          entry.value['revision_status'] == 'mastered',
                      onSubmit: _recordAnswer,
                      onImproved: () => _markSessionImproved(entry.value),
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
                isSelected: selectedFilter == 'mastered',
                onTap: () => _toggleSummaryFilter('mastered'),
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
      ('mastered', language.text(hi: 'सुधारे', en: 'Improved')),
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

  Widget _improvedSummaryCard(dynamic language, int masteredCount) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.tk.success.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Icon(Icons.verified_rounded, color: context.tk.success, size: 46),
          const SizedBox(height: 10),
          Text(
            masteredCount > 0
                ? language.text(
                    hi: 'शाबाश! आपने कुल $masteredCount प्रश्न सुधार लिए हैं।',
                    en: 'Great job! You have improved $masteredCount questions.',
                  )
                : language.text(
                    hi: 'अभी कोई प्रश्न सुधारा नहीं गया है।',
                    en: 'No improved questions yet.',
                  ),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: navy,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            masteredCount > 0
                ? language.text(
                    hi: 'सही हल किए गए प्रश्न रिवीज़न कतार से हटा दिए जाते हैं ताकि आप केवल गलत और छोड़े गए प्रश्नों पर ध्यान दे सकें। इस सत्र में सुधारे गए प्रश्न यहीं दिखाई देंगे।',
                    en: 'Mastered questions are cleared from the pending revision queue so you can focus on wrong and skipped ones. Questions you improve in this session appear right here.',
                  )
                : language.text(
                    hi: 'रिवीज़न में किसी गलत या छोड़े गए प्रश्न का सही उत्तर देने पर वह यहाँ जुड़ जाएगा।',
                    en: 'Answer any wrong or skipped question correctly in Revision Hub to see your progress here.',
                  ),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.tk.textSecondary,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () {
              setState(() {
                selectedFilter = 'all';
                selectedSubjectId = null;
                selectedTopicId = null;
              });
            },
            icon: const Icon(Icons.list_alt_rounded, size: 17),
            label: Text(
              language.text(
                hi: 'सभी रिवीज़न प्रश्न देखें',
                en: 'View All Revision Questions',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(dynamic language) {
    final hasFilter = selectedFilter != 'all' ||
        selectedSubjectId != null ||
        selectedTopicId != null ||
        _searchController.text.trim().isNotEmpty;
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
            hasFilter
                ? language.text(
                    hi: 'इस फ़िल्टर में कोई प्रश्न नहीं है।',
                    en: 'No questions match this filter.',
                  )
                : language.text(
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
            hasFilter
                ? language.text(
                    hi: 'बाकी सभी प्रश्न देखने के लिए फ़िल्टर हटाएँ।',
                    en: 'Clear filters to view all revision questions.',
                  )
                : language.text(
                    hi: 'टेस्ट पूरा करने के बाद गलत और छोड़े गए प्रश्न यहाँ दिखाई देंगे।',
                    en: 'Incorrect and skipped questions will appear here after you submit a test.',
                  ),
            textAlign: TextAlign.center,
            style: TextStyle(color: context.tk.textSecondary, fontSize: 12),
          ),
          if (hasFilter) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () {
                _searchController.clear();
                setState(() {
                  selectedFilter = 'all';
                  selectedSubjectId = null;
                  selectedTopicId = null;
                });
              },
              icon: const Icon(Icons.filter_alt_off_rounded, size: 17),
              label: Text(
                language.text(hi: 'सभी प्रश्न दिखाएँ', en: 'Show All Questions'),
              ),
            ),
          ],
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
