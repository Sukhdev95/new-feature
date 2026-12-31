part of '../test_screen.dart';

extension _TestScreenGridExtension on _TestScreenState {
  // CBT Exam Style Full Question Grid Bottom Sheet
  void _openFullQuestionGrid(List<Map<String, dynamic>> questions) {
    String sheetFilter = _paletteFilter;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.tk.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final filteredIndexes = <int>[];
            for (int i = 0; i < questions.length; i++) {
              final qId = questions[i]['id'] as String;
              final answered = selectedAnswers.containsKey(qId);
              final review = markedForReview.contains(qId);
              if (sheetFilter == 'unanswered' && answered) continue;
              if (sheetFilter == 'review' && !review) continue;
              filteredIndexes.add(i);
            }

            Widget filterPill(String value, String label) {
              final active = sheetFilter == value;
              return ChoiceChip(
                selected: active,
                label: Text(label),
                selectedColor: context.tk.primarySoft,
                backgroundColor: context.tk.background,
                labelStyle: TextStyle(
                  color: active ? context.tk.primary : context.tk.textSecondary,
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
                onSelected: (_) => setSheetState(() => sheetFilter = value),
              );
            }

            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.72,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.grid_view_rounded, color: context.tk.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Question Navigator (${selectedAnswers.length}/${questions.length})',
                              style: TextStyle(
                                color: context.tk.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(sheetContext),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          filterPill('all', 'All (${questions.length})'),
                          filterPill('unanswered', 'Unanswered (${questions.length - selectedAnswers.length})'),
                          filterPill('review', 'Review (${markedForReview.length})'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          _buildLegendItem(context.tk.success, 'Answered'),
                          _buildLegendItem(context.tk.warning, 'Review'),
                          _buildLegendItem(context.tk.primary, 'Current'),
                          _buildLegendItem(context.tk.surface, 'Not Answered', hasBorder: true),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (filteredIndexes.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 28),
                          child: Text(
                            'No questions in this filter.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: context.tk.textSecondary),
                          ),
                        )
                      else
                        Flexible(
                          child: GridView.builder(
                            shrinkWrap: true,
                            itemCount: filteredIndexes.length,
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 6,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                            ),
                            itemBuilder: (_, idx) {
                              final qIndex = filteredIndexes[idx];
                              final qId = questions[qIndex]['id'] as String;
                              final isAnswered = selectedAnswers.containsKey(qId);
                              final isCurrent = currentIndex == qIndex;
                              final isReview = markedForReview.contains(qId);
                              final bg = isCurrent
                                  ? context.tk.primary
                                  : isReview
                                      ? context.tk.warning
                                      : isAnswered
                                          ? context.tk.success
                                          : context.tk.background;

                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  Navigator.pop(sheetContext);
                                  goToQuestion(qIndex);
                                },
                                child: Container(
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: bg,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isCurrent ? context.tk.primary : context.tk.border,
                                      width: isCurrent ? 2 : 1,
                                    ),
                                  ),
                                  child: Text(
                                    '${qIndex + 1}',
                                    style: TextStyle(
                                      color: isCurrent || isReview || isAnswered
                                          ? Colors.white
                                          : context.tk.textSecondary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              );
                            },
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

  // Question Palette को खोलने-बंद करने योग्य रखें ताकि Question के लिए जगह रहे।
  Widget buildQuestionPalette(List<Map<String, dynamic>> questions) {
    final visibleIndexes = <int>[];
    for (int i = 0; i < questions.length; i++) {
      final qId = questions[i]['id'] as String;
      final answered = selectedAnswers.containsKey(qId);
      final review = markedForReview.contains(qId);
      if (_paletteFilter == 'unanswered' && answered) continue;
      if (_paletteFilter == 'review' && !review) continue;
      visibleIndexes.add(i);
    }

    Widget paletteTab(String value, String label) {
      final selected = _paletteFilter == value;
      return ChoiceChip(
        selected: selected,
        label: Text(label),
        visualDensity: VisualDensity.compact,
        selectedColor: context.tk.primarySoft,
        backgroundColor: context.tk.background,
        labelStyle: TextStyle(
          color: selected ? context.tk.primary : context.tk.textSecondary,
          fontSize: 11,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        onSelected: (_) => _setPaletteFilter(value),
      );
    }

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      elevation: 0,
      color: context.tk.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: context.tk.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 14),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        leading: Icon(Icons.grid_view_rounded, color: context.tk.primary),
        title: Text('Question Palette / प्रश्न सूची',
          style: TextStyle(color: context.tk.primary, fontSize: 13, fontWeight: FontWeight.w800)),
        subtitle: Text('${selectedAnswers.length} of ${questions.length} answered • Tap a number to navigate',
          style: TextStyle(fontSize: 10, color: context.tk.textSecondary)),
        children: [
          Wrap(
            spacing: 7,
            runSpacing: 6,
            children: [
              paletteTab('all', 'All'),
              paletteTab('unanswered', 'Unanswered'),
              paletteTab('review', 'Review'),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _buildLegendItem(context.tk.success, 'Answered'),
              _buildLegendItem(context.tk.warning, 'Review'),
              _buildLegendItem(context.tk.primary, 'Current'),
              _buildLegendItem(context.tk.surface, 'Not Answered', hasBorder: true),
            ],
          ),
          const SizedBox(height: 14),
          if (visibleIndexes.isEmpty)
            Text(
              'No questions in this filter.',
              style: TextStyle(fontSize: 12, color: context.tk.textSecondary),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: (MediaQuery.of(context).size.height * 0.28).clamp(140.0, 240.0),
              ),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 9,
                  runSpacing: 9,
              children: visibleIndexes.map((index) {
                final questionId = questions[index]['id'] as String;
                final isAnswered = selectedAnswers.containsKey(questionId);
                final isCurrent = currentIndex == index;
                final isReview = markedForReview.contains(questionId);
                final backgroundColor = isCurrent
                    ? context.tk.primary
                    : isReview
                        ? context.tk.warning
                        : isAnswered
                            ? context.tk.success
                            : context.tk.background;

                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => goToQuestion(index),
                  child: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: backgroundColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isCurrent ? context.tk.primary : context.tk.border,
                        width: isCurrent ? 2 : 1,
                      ),
                    ),
                    child: Text('${index + 1}',
                      style: TextStyle(
                        color: isCurrent || isReview || isAnswered ? Colors.white : context.tk.textSecondary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      )),
                  ),
                );
              }).toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // Navigation Legend का एक Item बनाएँ
  Widget _buildLegendItem(Color color, String label, {bool hasBorder = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 15,
          height: 15,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: hasBorder ? Border.all(color: Colors.black26) : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 12)),
      ],
    );
  }

  // चुनी हुई भाषा का Text प्राप्त करें।
}
