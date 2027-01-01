part of '../revision_screen.dart';

class _RevisionQuestionCard extends StatefulWidget {
  final Map<String, dynamic> question;
  final int index;
  final bool isHindi;
  final double fontScale;
  final bool isImproved;
  final Future<Map<String, dynamic>> Function(String, String) onSubmit;
  final VoidCallback? onImproved;

  const _RevisionQuestionCard({
    super.key,
    required this.question,
    required this.index,
    required this.isHindi,
    this.fontScale = 1.0,
    this.isImproved = false,
    required this.onSubmit,
    this.onImproved,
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
      if (result['is_correct'] == true) {
        widget.onImproved?.call();
      }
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
              if (widget.isImproved)
                _statusPill(
                  widget.isHindi ? 'सुधारा गया' : 'Improved',
                  this.context.tk.success,
                )
              else if (question['revision_status'] == 'unanswered')
                _statusPill(
                  widget.isHindi ? 'छोड़ा गया' : 'Skipped',
                  this.context.tk.warning,
                )
              else
                _statusPill(
                  widget.isHindi ? 'गलत उत्तर' : 'Incorrect',
                  this.context.tk.error,
                ),
              const SizedBox(width: 2),
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: Icon(
                  Icons.flag_outlined,
                  size: 18,
                  color: this.context.tk.textSecondary,
                ),
                tooltip: widget.isHindi ? 'प्रश्न की रिपोर्ट करें' : 'Report Question',
                onPressed: () {
                  final qId = question['question_id']?.toString() ?? '';
                  if (qId.isNotEmpty) {
                    showReportQuestionSheet(context, questionId: qId);
                  }
                },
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