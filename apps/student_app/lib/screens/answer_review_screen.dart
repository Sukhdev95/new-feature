import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/bookmark_service.dart';
import '../widgets/report_question_sheet.dart';
import 'testkosh_theme.dart';

// TestKosh Answer Review Screen
class AnswerReviewScreen extends StatefulWidget {
  final String attemptId;
  final String testTitle;

  const AnswerReviewScreen({
    super.key,
    required this.attemptId,
    required this.testTitle,
  });

  @override
  State<AnswerReviewScreen> createState() => _AnswerReviewScreenState();
}

class _AnswerReviewScreenState extends State<AnswerReviewScreen> {
  // Supabase se review data load karne ke liye
  late Future<List<Map<String, dynamic>>> reviewFuture;

  OverlayEntry? _questionLanguageHintEntry;
  final LayerLink _questionLanguageIconLink = LayerLink();

  // Answer Review की भाषा App Language से स्वतंत्र रहेगी; शुरुआत Hindi से होगी।
  bool _isQuestionHindi = true;

  // Summary पर टैप करने पर उसी श्रेणी के प्रश्न दिखाएँ।
  String? _activeFilter;
  bool _onlyMarkedForReview = false;
  bool _onlyBookmarked = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Bookmark & Font Scaling
  final BookmarkService _bookmarkService = BookmarkService();
  Set<String> _bookmarkedIds = {};
  final Set<String> _togglingBookmarkIds = {};
  double _fontScale = 1.0;

  Color get navy => context.tk.primary;
  Color get orange => context.tk.accent;
  Color get pageBackground => context.tk.background;

  @override
  void dispose() {
    _searchController.dispose();
    _questionLanguageHintEntry?.remove();
    _questionLanguageHintEntry = null;
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    reviewFuture = loadReview();
    _loadBookmarks();

    // स्क्रीन खुलते ही Translate आइकन के ठीक नीचे Info Bubble दिखाएँ।
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showQuestionLanguageHint();
    });
  }

  Future<void> _loadBookmarks() async {
    try {
      final ids = await _bookmarkService.getBookmarkedQuestionIds();
      if (mounted) {
        setState(() => _bookmarkedIds = ids);
      }
    } catch (_) {
      // Bookmark state optional है; failure पर review बाधित न हो।
    }
  }

  Future<void> _toggleBookmark(String questionId, bool isHindi) async {
    if (questionId.isEmpty || _togglingBookmarkIds.contains(questionId)) return;
    final wasSaved = _bookmarkedIds.contains(questionId);
    setState(() {
      _togglingBookmarkIds.add(questionId);
      if (wasSaved) {
        _bookmarkedIds.remove(questionId);
      } else {
        _bookmarkedIds.add(questionId);
      }
    });

    try {
      if (wasSaved) {
        await _bookmarkService.removeBookmark(questionId);
      } else {
        await _bookmarkService.saveBookmark(questionId);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(
            wasSaved
                ? (isHindi ? 'प्रश्न बुकमार्क से हटा दिया गया।' : 'Removed from Saved Questions.')
                : (isHindi ? 'प्रश्न Saved Questions में सेव हो गया।' : 'Saved to Saved Questions.'),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (wasSaved) {
          _bookmarkedIds.add(questionId);
        } else {
          _bookmarkedIds.remove(questionId);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isHindi
                ? 'बुकमार्क अपडेट नहीं हो सका। कृपया पुनः प्रयास करें।'
                : 'Could not update bookmark. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _togglingBookmarkIds.remove(questionId));
      }
    }
  }


  // Translate आइकन के पास 3 सेकंड के लिए जानकारी दिखाएँ।
  void _showQuestionLanguageHint() {
    final overlay = Overlay.of(context);
    _questionLanguageHintEntry?.remove();

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayContext) => Positioned.fill(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            CompositedTransformFollower(
              link: _questionLanguageIconLink,
              showWhenUnlinked: false,
              targetAnchor: Alignment.bottomRight,
              followerAnchor: Alignment.topRight,
              // बॉक्स को Translate आइकन के बिल्कुल पास रखें।
              offset: const Offset(0, 1),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 290),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: overlayContext.tk.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: overlayContext.tk.primary.withValues(alpha: 0.25),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: overlayContext.tk.primary,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      const Flexible(
                        child: Text(
                          'प्रश्न और विकल्पों की भाषा बदलने के लिए Translate आइकन पर टैप करें।',
                          style: TextStyle(fontSize: 12, height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    _questionLanguageHintEntry = entry;
    overlay.insert(entry);
    Future.delayed(const Duration(seconds: 3), () {
      if (entry.mounted) entry.remove();
      if (identical(_questionLanguageHintEntry, entry)) {
        _questionLanguageHintEntry = null;
      }
    });
  }

  // Database Function se answer review lana – RPC और parameters वही रहेंगे।
  Future<List<Map<String, dynamic>>> loadReview() async {
    final response = await Supabase.instance.client.rpc(
      'get_attempt_review',
      params: {
        'p_attempt_id': widget.attemptId,
      },
    );

    return List<Map<String, dynamic>>.from(response);
  }

  // Answer Review में चुनी हुई भाषा का Text प्राप्त करें
  String _getLocalizedText(
    Map<String, dynamic> data, {
    required bool isHindi,
    required String hindiKey,
    required String englishKey,
    required String fallbackKey,
  }) {
    final preferredKey = isHindi ? hindiKey : englishKey;
    final secondaryKey = isHindi ? englishKey : hindiKey;

    final preferredText = data[preferredKey]?.toString().trim();
    if (preferredText != null && preferredText.isNotEmpty) {
      return preferredText;
    }

    final secondaryText = data[secondaryKey]?.toString().trim();
    if (secondaryText != null && secondaryText.isNotEmpty) {
      return secondaryText;
    }

    return data[fallbackKey]?.toString() ?? '';
  }

  // एक Question के उत्तर की स्थिति पहचानें
  String _questionStatus(
    Map<String, dynamic> question, {
    required bool isHindi,
  }) {
    final selectedId = question['selected_option_id']?.toString();
    final isCorrect = question['is_correct'] == true;

    if (isCorrect) return isHindi ? 'सही उत्तर' : 'Correct';
    if (selectedId == null) return isHindi ? 'अनुत्तरित' : 'Unattempted';
    return isHindi ? 'गलत उत्तर' : 'Incorrect';
  }

  Color _statusColor(Map<String, dynamic> question) {
    if (question['is_correct'] == true) {
      return context.tk.success;
    }
    if (question['selected_option_id'] == null) {
      return context.tk.warning;
    }
    return context.tk.error;
  }

  // Answer Option को उसके सही/चुने हुए Status के अनुसार दिखाएँ
  Widget _buildOption({
    required Map<String, dynamic> option,
    required String? selectedId,
    required String? correctId,
    required bool isHindi,
  }) {
    final optionId = option['id'].toString();
    final isSelected = optionId == selectedId;
    final isAnswer = optionId == correctId;

    Color borderColor = context.tk.border;
    Color backgroundColor = context.tk.surface;
    Color textColor = context.tk.textPrimary;
    IconData? trailingIcon;
    Color? iconColor;

    if (isAnswer) {
      borderColor = context.tk.success;
      backgroundColor = context.tk.successSoft;
      trailingIcon = Icons.check_circle_rounded;
      iconColor = context.tk.success;
    } else if (isSelected) {
      borderColor = context.tk.error;
      backgroundColor = context.tk.errorSoft;
      trailingIcon = Icons.cancel_rounded;
      iconColor = context.tk.error;
    }

    final optionText = _getLocalizedText(
      option,
      isHindi: isHindi,
      hindiKey: 'option_text_hi',
      englishKey: 'option_text_en',
      fallbackKey: 'option_text',
    );

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border.all(color: borderColor, width: isAnswer || isSelected ? 1.4 : 1),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              optionText,
              style: TextStyle(
                color: textColor,
                fontSize: 14 * _fontScale,
                height: 1.4,
                fontWeight: isAnswer || isSelected
                    ? FontWeight.w600
                    : FontWeight.normal,
              ),
            ),
          ),
          if (trailingIcon != null)
            Icon(trailingIcon, color: iconColor, size: 21),
        ],
      ),
    );
  }

  // Review question card
  Widget _buildQuestionCard({
    required Map<String, dynamic> question,
    required int index,
    required bool isHindi,
  }) {
    final options = List<Map<String, dynamic>>.from(
      question['options'] ?? [],
    );
    final selectedId = question['selected_option_id']?.toString();
    final correctId = question['correct_option_id']?.toString();
    //final isCorrect = question['is_correct'] == true;
    final isMarkedForReview = question['is_marked_for_review'] == true;
    final marks = (question['marks_awarded'] as num?)?.toDouble() ?? 0;

    final questionText = _getLocalizedText(
      question,
      isHindi: isHindi,
      hindiKey: 'question_text_hi',
      englishKey: 'question_text_en',
      fallbackKey: 'question_text',
    );
    final explanationText = _getLocalizedText(
      question,
      isHindi: isHindi,
      hindiKey: 'explanation_text_hi',
      englishKey: 'explanation_text_en',
      fallbackKey: 'explanation',
    );

    final statusColor = _statusColor(question);

    final questionId =
        (question['question_id'] ?? question['id'] ?? '').toString();
    final isBookmarked =
        questionId.isNotEmpty && _bookmarkedIds.contains(questionId);
    final isTogglingBookmark = _togglingBookmarkIds.contains(questionId);
    final imageUrl =
        (question['question_image_url'] ?? '').toString().trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.tk.border),
        boxShadow: [
          BoxShadow(
            color: navy.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Question number, status badge और Bookmark button
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: context.tk.primarySoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  isHindi ? 'प्रश्न $index' : 'Question $index',
                  style: TextStyle(
                    color: navy,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Spacer(),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    _questionStatus(question, isHindi: isHindi),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
              if (questionId.isNotEmpty) ...[
                const SizedBox(width: 4),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: isHindi ? 'प्रश्न की रिपोर्ट करें' : 'Report Question',
                  onPressed: () => showReportQuestionSheet(context, questionId: questionId),
                  icon: Icon(Icons.flag_outlined, color: context.tk.error, size: 20),
                ),
                const SizedBox(width: 2),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: isBookmarked
                      ? (isHindi ? 'बुकमार्क हटाएँ' : 'Remove Bookmark')
                      : (isHindi ? 'प्रश्न सेव करें' : 'Save Question'),
                  onPressed: isTogglingBookmark
                      ? null
                      : () => _toggleBookmark(questionId, isHindi),
                  icon: Icon(
                    isBookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: isBookmarked ? orange : context.tk.textSecondary,
                    size: 22,
                  ),
                ),
              ],
            ],
          ),
          if (isMarkedForReview) ...[
            const SizedBox(height: 11),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: context.tk.goldSoft,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: orange.withValues(alpha: 0.55)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.flag_rounded, color: orange, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    isHindi ? 'रिव्यू के लिए मार्क किया था' : 'Marked for Review',
                    style: TextStyle(
                      color: context.tk.warning,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 15),

          // Question text – चुनी हुई भाषा और Font Scale के अनुसार
          Text(
            questionText,
            style: TextStyle(
              color: context.tk.textPrimary,
              fontSize: 15 * _fontScale,
              height: 1.55,
              fontWeight: FontWeight.w700,
            ),
          ),

          if (imageUrl.isNotEmpty) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                imageUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ],

          const SizedBox(height: 14),

          // सभी Options; सही और चुना हुआ उत्तर अलग रंग में
          ...options.map(
            (option) => _buildOption(
              option: option,
              selectedId: selectedId,
              correctId: correctId,
              isHindi: isHindi,
            ),
          ),

          const SizedBox(height: 5),

          // Marks Awarded
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: context.tk.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isHindi ? 'प्राप्त अंक' : 'Marks Awarded',
                  style: TextStyle(
                    color: context.tk.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  marks.toStringAsFixed(2),
                  style: TextStyle(
                    color: navy,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),

          // Explanation उपलब्ध होने पर ही दिखाएँ
          if (explanationText.isNotEmpty) ...[
            const SizedBox(height: 13),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: context.tk.goldSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.tk.goldSoft),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.lightbulb_outline_rounded,
                        color: context.tk.warning,
                        size: 18,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        isHindi ? 'व्याख्या' : 'Explanation',
                        style: TextStyle(
                          color: navy,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    explanationText,
                    style: TextStyle(
                      color: context.tk.textSecondary,
                      fontSize: 13 * _fontScale,
                      height: 1.55,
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

  @override
  Widget build(BuildContext context) {
    // Answer Review की भाषा अलग से नियंत्रित करें; Default Hindi है।
    final isHindi = _isQuestionHindi;

    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        title: Text(
          isHindi ? 'उत्तर समीक्षा' : 'Answer Review',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        backgroundColor: context.tk.header,
        foregroundColor: context.tk.onHeader,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: isHindi ? 'अक्षर छोटे करें' : 'Decrease font size',
            onPressed: _fontScale <= 0.85
                ? null
                : () => setState(
                      () => _fontScale = (_fontScale - 0.1).clamp(0.85, 1.35),
                    ),
            icon: const Icon(Icons.text_decrease_rounded, size: 20),
          ),
          IconButton(
            tooltip: isHindi ? 'अक्षर बड़े करें' : 'Increase font size',
            onPressed: _fontScale >= 1.35
                ? null
                : () => setState(
                      () => _fontScale = (_fontScale + 0.1).clamp(0.85, 1.35),
                    ),
            icon: const Icon(Icons.text_increase_rounded, size: 20),
          ),
          CompositedTransformTarget(
            link: _questionLanguageIconLink,
            child: IconButton(
              tooltip: isHindi ? 'View Q&A in English' : 'प्रश्न हिन्दी में देखें',
              onPressed: () {
                setState(() => _isQuestionHindi = !_isQuestionHindi);
              },
              icon: const Icon(Icons.translate_rounded),
            ),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: reviewFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: CircularProgressIndicator(color: navy),
            );
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.cloud_off_rounded,
                      color: context.tk.textMuted,
                      size: 52,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isHindi
                          ? 'उत्तर समीक्षा लोड नहीं हो सकी।'
                          : 'Answer review could not be loaded.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: context.tk.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isHindi
                          ? 'Internet Connection जाँचकर दोबारा प्रयास करें।'
                          : 'Check your internet connection and try again.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.tk.textSecondary),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      onPressed: () {
                        setState(() {
                          reviewFuture = loadReview();
                        });
                      },
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(isHindi ? 'दोबारा प्रयास करें' : 'Retry'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: navy,
                        foregroundColor: context.tk.onPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final questions = snapshot.data!;

          if (questions.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.quiz_outlined,
                      size: 52,
                      color: context.tk.textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isHindi
                          ? 'इस टेस्ट के लिए कोई Question उपलब्ध नहीं है।'
                          : 'No questions are available for this test.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.tk.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          // Summary counts RPC से आए उन्हीं question fields पर आधारित हैं।
          final correctCount =
              questions.where((q) => q['is_correct'] == true).length;
          final unansweredCount = questions
              .where((q) => q['selected_option_id'] == null)
              .length;
          final wrongCount = questions.length - correctCount - unansweredCount;
          final markedCount = questions
              .where((q) => q['is_marked_for_review'] == true)
              .length;
          final bookmarkedInTestCount = questions.where((q) {
            final qid = (q['question_id'] ?? q['id'] ?? '').toString();
            return qid.isNotEmpty && _bookmarkedIds.contains(qid);
          }).length;

          final normalizedQuery = _searchQuery.trim().toLowerCase();
          final hasActiveFilters = _activeFilter != null ||
              _onlyMarkedForReview ||
              _onlyBookmarked ||
              normalizedQuery.isNotEmpty;

          // चुने हुए Summary Filter, Marked for Review, Saved और Search के अनुसार प्रश्न छाँटें।
          final visibleQuestions = questions.where((question) {
            final matchesStatus = switch (_activeFilter) {
              'correct' => question['is_correct'] == true,
              'wrong' => question['is_correct'] != true &&
                  question['selected_option_id'] != null,
              'skipped' => question['selected_option_id'] == null,
              _ => true,
            };
            if (!matchesStatus) return false;

            if (_onlyMarkedForReview &&
                question['is_marked_for_review'] != true) {
              return false;
            }

            if (_onlyBookmarked) {
              final qid =
                  (question['question_id'] ?? question['id'] ?? '').toString();
              if (qid.isEmpty || !_bookmarkedIds.contains(qid)) {
                return false;
              }
            }

            if (normalizedQuery.isNotEmpty) {
              final buffer = StringBuffer()
                ..write(question['question_text_hi'] ?? '')
                ..write(' ')
                ..write(question['question_text_en'] ?? '')
                ..write(' ')
                ..write(question['question_text'] ?? '')
                ..write(' ')
                ..write(question['explanation_text_hi'] ?? '')
                ..write(' ')
                ..write(question['explanation_text_en'] ?? '')
                ..write(' ')
                ..write(question['explanation_text'] ?? '');

              final options = question['options'];
              if (options is List) {
                for (final opt in options) {
                  if (opt is Map) {
                    buffer
                      ..write(' ')
                      ..write(opt['option_text_hi'] ?? '')
                      ..write(' ')
                      ..write(opt['option_text_en'] ?? '')
                      ..write(' ')
                      ..write(opt['option_text'] ?? '');
                  }
                }
              }

              if (!buffer.toString().toLowerCase().contains(normalizedQuery)) {
                return false;
              }
            }

            return true;
          }).toList();

          return RefreshIndicator(
            color: navy,
            onRefresh: () async {
              final refreshed = loadReview();
              setState(() {
                reviewFuture = refreshed;
              });
              await refreshed;
            },
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              itemCount: visibleQuestions.isEmpty
                  ? 2
                  : visibleQuestions.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  // शीर्ष Summary Header
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [context.tk.header, context.tk.header],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isHindi ? 'आपका टेस्ट रिव्यू' : 'Your Test Review',
                                style: TextStyle(
                                  color: context.tk.onHeader,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                widget.testTitle,
                                style: TextStyle(
                                  color: context.tk.onHeader.withValues(alpha: 0.75),
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                isHindi
                                    ? 'कुल ${questions.length} प्रश्नों का विश्लेषण'
                                    : 'Analysis of ${questions.length} questions',
                                style: TextStyle(
                                  color: context.tk.onHeader,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _summaryChip(
                              isHindi ? 'सही' : 'Correct',
                              correctCount,
                              context.tk.success,
                              isSelected: _activeFilter == 'correct',
                              onTap: () => setState(() {
                                _activeFilter = _activeFilter == 'correct' ? null : 'correct';
                              }),
                            ),
                            _summaryChip(
                              isHindi ? 'गलत' : 'Wrong',
                              wrongCount,
                              context.tk.error,
                              isSelected: _activeFilter == 'wrong',
                              onTap: () => setState(() {
                                _activeFilter = _activeFilter == 'wrong' ? null : 'wrong';
                              }),
                            ),
                            _summaryChip(
                              isHindi ? 'छोड़े' : 'Skipped',
                              unansweredCount,
                              context.tk.warning,
                              isSelected: _activeFilter == 'skipped',
                              onTap: () => setState(() {
                                _activeFilter = _activeFilter == 'skipped' ? null : 'skipped';
                              }),
                            ),
                          ],
                        ),
                        const SizedBox(height: 11),
                        TextField(
                          controller: _searchController,
                          onChanged: (value) => setState(() {
                            _searchQuery = value;
                          }),
                          style: TextStyle(
                            color: context.tk.textPrimary,
                            fontSize: 13.5,
                          ),
                          decoration: InputDecoration(
                            hintText: isHindi
                                ? 'प्रश्न या विकल्प खोजें...'
                                : 'Search questions or options...',
                            hintStyle: TextStyle(
                              color: context.tk.textMuted,
                              fontSize: 13,
                            ),
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              color: context.tk.textMuted,
                              size: 20,
                            ),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: Icon(
                                      Icons.close_rounded,
                                      color: context.tk.textMuted,
                                      size: 18,
                                    ),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: context.tk.surface,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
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
                              borderSide: BorderSide(color: context.tk.primary),
                            ),
                          ),
                        ),
                        const SizedBox(height: 9),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            FilterChip(
                              selected: _onlyMarkedForReview,
                              avatar: Icon(
                                Icons.bookmark_rounded,
                                size: 16,
                                color: _onlyMarkedForReview
                                    ? context.tk.accent
                                    : context.tk.textMuted,
                              ),
                              label: Text(
                                isHindi
                                    ? 'रिव्यू के लिए चिह्नित ($markedCount)'
                                    : 'Marked for Review ($markedCount)',
                              ),
                              selectedColor:
                                  context.tk.accent.withValues(alpha: 0.14),
                              backgroundColor: context.tk.surface,
                              labelStyle: TextStyle(
                                color: _onlyMarkedForReview
                                    ? context.tk.accent
                                    : context.tk.textSecondary,
                                fontSize: 12,
                                fontWeight: _onlyMarkedForReview
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                              side: BorderSide(
                                color: _onlyMarkedForReview
                                    ? context.tk.accent.withValues(alpha: 0.45)
                                    : context.tk.border,
                              ),
                              showCheckmark: false,
                              onSelected: (selected) => setState(() {
                                _onlyMarkedForReview = selected;
                              }),
                            ),
                            FilterChip(
                              selected: _onlyBookmarked,
                              avatar: Icon(
                                Icons.bookmarks_rounded,
                                size: 16,
                                color: _onlyBookmarked
                                    ? context.tk.primary
                                    : context.tk.textMuted,
                              ),
                              label: Text(
                                isHindi
                                    ? 'सेव किए ($bookmarkedInTestCount)'
                                    : 'Saved ($bookmarkedInTestCount)',
                              ),
                              selectedColor:
                                  context.tk.primary.withValues(alpha: 0.14),
                              backgroundColor: context.tk.surface,
                              labelStyle: TextStyle(
                                color: _onlyBookmarked
                                    ? context.tk.primary
                                    : context.tk.textSecondary,
                                fontSize: 12,
                                fontWeight: _onlyBookmarked
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                              side: BorderSide(
                                color: _onlyBookmarked
                                    ? context.tk.primary.withValues(alpha: 0.45)
                                    : context.tk.border,
                              ),
                              showCheckmark: false,
                              onSelected: (selected) => setState(() {
                                _onlyBookmarked = selected;
                              }),
                            ),
                            if (hasActiveFilters)
                              ActionChip(
                                avatar: Icon(
                                  Icons.filter_alt_off_rounded,
                                  size: 15,
                                  color: context.tk.primary,
                                ),
                                label: Text(
                                  isHindi ? 'फ़िल्टर हटाएँ' : 'Clear Filters',
                                  style: TextStyle(
                                    color: context.tk.primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                backgroundColor: context.tk.primarySoft,
                                side: BorderSide(
                                  color: context.tk.primary
                                      .withValues(alpha: 0.25),
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _activeFilter = null;
                                    _onlyMarkedForReview = false;
                                    _onlyBookmarked = false;
                                    _searchQuery = '';
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          !hasActiveFilters
                              ? (isHindi
                                  ? 'प्रत्येक प्रश्न के सही उत्तर और अपनी प्रतिक्रिया देखें।'
                                  : 'Compare your response with the correct answer for each question.')
                              : (isHindi
                                  ? '${questions.length} में से ${visibleQuestions.length} प्रश्न दिखाए जा रहे हैं।'
                                  : 'Showing ${visibleQuestions.length} of ${questions.length} questions.'),
                          style: TextStyle(
                            color: context.tk.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                if (visibleQuestions.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 28,
                    ),
                    decoration: BoxDecoration(
                      color: context.tk.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.tk.border),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 42,
                          color: context.tk.textMuted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          isHindi
                              ? 'फ़िल्टर से मिलता कोई प्रश्न नहीं मिला'
                              : 'No questions match your filters',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: context.tk.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isHindi
                              ? 'सभी प्रश्न देखने के लिए फ़िल्टर या खोज हटाएँ।'
                              : 'Clear filters or search to view all questions.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: context.tk.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _activeFilter = null;
                              _onlyMarkedForReview = false;
                              _onlyBookmarked = false;
                              _searchQuery = '';
                            });
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 17),
                          label: Text(
                            isHindi ? 'सभी प्रश्न दिखाएँ' : 'Show All Questions',
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return _buildQuestionCard(
                  question: visibleQuestions[index - 1],
                  index: questions.indexOf(visibleQuestions[index - 1]) + 1,
                  isHindi: isHindi,
                );
              },
            ),
          );
        },
      ),
    );
  }

  // Summary के तीन tappable count cards
  Widget _summaryChip(
    String label,
    int count,
    Color color, {
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 5),
          decoration: BoxDecoration(
            color: context.tk.surface,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: isSelected ? color : color.withValues(alpha: 0.22),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(
                '$count',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.tk.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}