part of '../leaderboard_screen.dart';

extension _LeaderboardWidgetsExtension on _LeaderboardScreenState {
  // Interactive Top-3 Podium (#2 Left, #1 Center Elevated, #3 Right)
  // Jab #2 ya #3 khali ho to wahan "Open Spot" placeholder dikhega taaki Podium balanced lage
  Widget _buildTopThreePodium(
    List<_LeaderboardEntry> topThree,
    LanguageService language,
  ) {
    final tk = context.tk;
    final first = topThree.isNotEmpty ? topThree[0] : null;
    final second = topThree.length > 1 ? topThree[1] : null;
    final third = topThree.length > 2 ? topThree[2] : null;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
      decoration: BoxDecoration(
        color: tk.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tk.border),
        boxShadow: [
          BoxShadow(
            color: navy.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // #2 Silver Spot
              Expanded(
                child: second != null
                    ? _buildPodiumSpot(
                        entry: second,
                        rank: 2,
                        medalColor: const Color(0xFF94A3B8),
                        podiumHeight: 68,
                        avatarRadius: 24,
                        language: language,
                      )
                    : _buildEmptyPodiumSpot(
                        rank: 2,
                        medalColor: const Color(0xFF94A3B8),
                        podiumHeight: 68,
                        avatarRadius: 24,
                        language: language,
                      ),
              ),
              const SizedBox(width: 10),
              // #1 Gold Champion Spot
              Expanded(
                child: first != null
                    ? _buildPodiumSpot(
                        entry: first,
                        rank: 1,
                        medalColor: const Color(0xFFF59E0B),
                        podiumHeight: 88,
                        avatarRadius: 30,
                        isChampion: true,
                        language: language,
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(width: 10),
              // #3 Bronze Spot
              Expanded(
                child: third != null
                    ? _buildPodiumSpot(
                        entry: third,
                        rank: 3,
                        medalColor: const Color(0xFFD97706),
                        podiumHeight: 56,
                        avatarRadius: 22,
                        language: language,
                      )
                    : _buildEmptyPodiumSpot(
                        rank: 3,
                        medalColor: const Color(0xFFD97706),
                        podiumHeight: 56,
                        avatarRadius: 22,
                        language: language,
                      ),
              ),
            ],
          ),
          if (first != null && first.isCurrentUser) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: tk.accentSoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.auto_awesome_rounded, size: 16, color: orange),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      language.text(
                        hi: 'शानदार! आप इस लीडरबोर्ड में #1 स्थान पर हैं!',
                        en: 'Outstanding! You are leading at #1 on this board!',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: tk.textPrimary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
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

  Widget _buildPodiumSpot({
    required _LeaderboardEntry entry,
    required int rank,
    required Color medalColor,
    required double podiumHeight,
    required double avatarRadius,
    required LanguageService language,
    bool isChampion = false,
  }) {
    final tk = context.tk;
    final metricText = _rankingMetric == 'marks'
        ? '${entry.scorePercentage.toStringAsFixed(1)}%'
        : '${entry.accuracy.toStringAsFixed(1)}%';

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _showStudentDetailSheet(entry, language),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isChampion)
            const Icon(
              Icons.workspace_premium_rounded,
              color: Color(0xFFF59E0B),
              size: 25,
            )
          else
            const SizedBox(height: 20),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: medalColor, width: 2.5),
                  boxShadow: isChampion
                      ? [
                          BoxShadow(
                            color: medalColor.withValues(alpha: 0.30),
                            blurRadius: 10,
                          ),
                        ]
                      : null,
                ),
                child: CircleAvatar(
                  radius: avatarRadius,
                  backgroundColor: entry.isCurrentUser
                      ? navy
                      : medalColor.withValues(alpha: 0.16),
                  child: Text(
                    entry.initials,
                    style: TextStyle(
                      color: entry.isCurrentUser ? tk.onPrimary : navy,
                      fontWeight: FontWeight.w800,
                      fontSize: isChampion ? 17 : 13.5,
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: -7,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: medalColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '#$rank',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            entry.isCurrentUser
                ? '${entry.fullName} (${language.text(hi: 'आप', en: 'You')})'
                : entry.fullName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tk.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: isChampion ? 12.5 : 11.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            metricText,
            style: TextStyle(
              color: navy,
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 7),
          Container(
            height: podiumHeight,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  medalColor.withValues(alpha: 0.26),
                  medalColor.withValues(alpha: 0.07),
                ],
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              border: Border.all(
                color: medalColor.withValues(alpha: 0.42),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${entry.testsCount} ${language.text(hi: 'टेस्ट', en: 'Tests')}',
                  style: TextStyle(
                    color: tk.textPrimary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.accuracy.toStringAsFixed(0)}% Acc',
                  style: TextStyle(
                    color: tk.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Empty Podium Slot when fewer than 3 aspirants exist
  Widget _buildEmptyPodiumSpot({
    required int rank,
    required Color medalColor,
    required double podiumHeight,
    required double avatarRadius,
    required LanguageService language,
  }) {
    final tk = context.tk;
    return Opacity(
      opacity: 0.68,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 20),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: medalColor.withValues(alpha: 0.45),
                    width: 2,
                  ),
                ),
                child: CircleAvatar(
                  radius: avatarRadius,
                  backgroundColor: tk.surfaceSoft,
                  child: Icon(
                    Icons.person_outline_rounded,
                    color: tk.textMuted,
                    size: avatarRadius * 0.9,
                  ),
                ),
              ),
              Positioned(
                bottom: -7,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: medalColor.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '#$rank',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            language.text(hi: 'खाली स्थान', en: 'Open Spot'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tk.textSecondary,
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '—',
            style: TextStyle(
              color: tk.textMuted,
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 7),
          Container(
            height: podiumHeight,
            width: double.infinity,
            decoration: BoxDecoration(
              color: tk.surfaceSoft.withValues(alpha: 0.65),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              border: Border.all(color: tk.border),
            ),
            child: Center(
              child: Text(
                language.text(hi: 'प्रतीक्षा में', en: 'Waiting'),
                style: TextStyle(
                  color: tk.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Highlighted Card showing Logged-in Student's Standing & Next Target (when Rank > 3)
  Widget _buildMyStandingCard(
    _LeaderboardEntry myEntry,
    LanguageService language,
  ) {
    final tk = context.tk;
    String motivationText;
    if (myEntry.rank == 1) {
      motivationText = language.text(
        hi: 'शानदार! आप इस लीडरबोर्ड में #1 स्थान पर हैं!',
        en: 'Outstanding! You are leading at #1 on this board!',
      );
    } else {
      final above = _entries[myEntry.rank - 2];
      final diffMarks =
          (above.obtainedMarks - myEntry.obtainedMarks).clamp(0.1, 999999.0);
      motivationText = language.text(
        hi: 'रैंक #${myEntry.rank - 1} पर आने के लिए ${diffMarks.toStringAsFixed(1)} स्कोर % और चाहिए!',
        en: 'Just ${diffMarks.toStringAsFixed(1)} more score percentage points to reach Rank #${myEntry.rank - 1}!',
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tk.primarySoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: navy.withValues(alpha: 0.35), width: 1.3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: navy,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '#${myEntry.rank}',
                  style: TextStyle(
                    color: tk.onPrimary,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      language.text(
                        hi: 'आपकी वर्तमान स्थिति (${myEntry.fullName})',
                        en: 'Your Current Standing (${myEntry.fullName})',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: navy,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${myEntry.testsCount} ${language.text(hi: 'टेस्ट', en: 'Tests')}  •  '
                      '${myEntry.scorePercentage.toStringAsFixed(1)}% ${language.text(hi: 'स्कोर', en: 'Score')}  •  '
                      '${myEntry.accuracy.toStringAsFixed(1)}% ${language.text(hi: 'सटीकता', en: 'Accuracy')}',
                      style: TextStyle(
                        color: tk.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Icon(Icons.bolt_rounded, size: 16, color: orange),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  motivationText,
                  style: TextStyle(
                    color: tk.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Individual Student Row Card
  Widget _buildRankRow(_LeaderboardEntry entry, LanguageService language) {
    final tk = context.tk;
    final Color? badgeColor = switch (entry.rank) {
      1 => const Color(0xFFF59E0B),
      2 => const Color(0xFF94A3B8),
      3 => const Color(0xFFD97706),
      _ => null,
    };

    final primaryMetric = _rankingMetric == 'marks'
        ? '${entry.scorePercentage.toStringAsFixed(1)}%'
        : '${entry.accuracy.toStringAsFixed(1)}%';
    final secondaryMetric = _rankingMetric == 'marks'
        ? '${entry.testsCount} ${language.text(hi: 'टेस्ट', en: 'Tests')}'
        : '${entry.scorePercentage.toStringAsFixed(1)}% ${language.text(hi: 'स्कोर', en: 'Score')}';

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: entry.isCurrentUser ? tk.primarySoft : tk.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: entry.isCurrentUser ? navy : tk.border,
          width: entry.isCurrentUser ? 1.4 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => _showStudentDetailSheet(entry, language),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badgeColor != null
                      ? badgeColor.withValues(alpha: 0.16)
                      : tk.surfaceSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: badgeColor != null
                      ? Border.all(color: badgeColor, width: 1.2)
                      : null,
                ),
                child: Text(
                  '#${entry.rank}',
                  style: TextStyle(
                    color: badgeColor ?? navy,
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              CircleAvatar(
                radius: 19,
                backgroundColor:
                    entry.isCurrentUser ? navy : tk.primarySoft,
                child: Text(
                  entry.initials,
                  style: TextStyle(
                    color: entry.isCurrentUser ? tk.onPrimary : navy,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            entry.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tk.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        if (entry.isCurrentUser) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: orange,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              language.text(hi: 'आप', en: 'YOU'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${entry.testsCount} ${language.text(hi: 'टेस्ट', en: 'Tests')}  •  '
                      '${entry.correctAnswers} ${language.text(hi: 'सही उत्तर', en: 'Correct')}',
                      style: TextStyle(
                        color: tk.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    primaryMetric,
                    style: TextStyle(
                      color: navy,
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    secondaryMetric,
                    style: TextStyle(
                      color: tk.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Interactive Student Performance Breakdown Bottom Sheet
  void _showStudentDetailSheet(
    _LeaderboardEntry entry,
    LanguageService language,
  ) {
    final tk = context.tk;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: tk.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: tk.primarySoft,
                      child: Text(
                        entry.initials,
                        style: TextStyle(
                          color: navy,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.fullName,
                            style: TextStyle(
                              color: tk.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: tk.accentSoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              language.text(
                                hi: 'लीडरबोर्ड रैंक #${entry.rank}',
                                en: 'Leaderboard Rank #${entry.rank}',
                              ),
                              style: TextStyle(
                                color: orange,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _sheetStatBox(
                        label: language.text(hi: 'औसत स्कोर', en: 'Average Score'),
                        value: '${entry.scorePercentage.toStringAsFixed(1)}%',
                        color: navy,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _sheetStatBox(
                        label: language.text(hi: 'सटीकता', en: 'Accuracy'),
                        value: '${entry.accuracy.toStringAsFixed(1)}%',
                        color: tk.success,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _sheetStatBox(
                        label: language.text(hi: 'कुल टेस्ट', en: 'Tests Given'),
                        value: '${entry.testsCount}',
                        color: orange,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _sheetStatBox(
                        label: language.text(hi: 'सही उत्तर', en: 'Correct Qs'),
                        value:
                            '${entry.correctAnswers} / ${entry.attemptedQuestions}',
                        color: tk.info,
                      ),
                    ),
                  ],
                ),
                if (entry.isCurrentUser) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const PerformanceAnalyticsScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.insights_rounded, size: 18),
                      label: Text(
                        language.text(
                          hi: 'अपनी विस्तृत Performance रिपोर्ट देखें',
                          en: 'View Your Full Performance Analytics',
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _sheetStatBox({
    required String label,
    required String value,
    required Color color,
  }) {
    final tk = context.tk;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: tk.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tk.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 16.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: tk.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(LanguageService language) {
    final tk = context.tk;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.emoji_events_outlined, size: 58, color: tk.textMuted),
          const SizedBox(height: 12),
          Text(
            language.text(
              hi: 'इस समयावधि में अभी कोई रैंकिंग उपलब्ध नहीं है',
              en: 'No rankings available for this period yet',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: navy,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            language.text(
              hi: 'पहला टेस्ट सबमिट करें और लीडरबोर्ड पर #1 स्थान प्राप्त करें!',
              en: 'Submit a test now and claim the #1 spot on the leaderboard!',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: tk.textSecondary, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(LanguageService language) {
    final tk = context.tk;
    return Padding(
      padding: const EdgeInsets.all(26),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.cloud_off_rounded, size: 50, color: tk.textMuted),
          const SizedBox(height: 12),
          Text(
            language.text(
              hi: 'लीडरबोर्ड लोड नहीं हो सका',
              en: 'Could not load leaderboard',
            ),
            style: TextStyle(
              color: navy,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            language.text(
              hi: 'कृपया इंटरनेट कनेक्शन जाँचें और दोबारा प्रयास करें।',
              en: 'Please check your internet connection and try again.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: tk.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadLeaderboard,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(language.text(hi: 'दोबारा प्रयास करें', en: 'Retry')),
          ),
        ],
      ),
    );
  }
}
