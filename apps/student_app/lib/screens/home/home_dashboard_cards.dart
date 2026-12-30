part of '../home_screen.dart';

extension _HomeScreenCardsExtension on _HomeScreenState {
  Widget _continueLearningCard(dynamic language) {
    return _homeActionCard(
      icon: Icons.menu_book_rounded,
      title: language.text(hi: 'पढ़ाई जारी रखें', en: 'Continue Learning'),
      subtitle: language.text(
        hi: 'अपने उपलब्ध टेस्ट और अभ्यास देखें।',
        en: 'Explore your available tests and practice.',
      ),
      actionLabel: language.text(hi: 'टेस्ट देखें', en: 'View Tests'),
      onTap: () => _setSelectedTab(2),
    );
  }

  // आज Submit हुए Tests में हल किए गए प्रश्नों के आधार पर दैनिक लक्ष्य।
  Widget _dailyStudyGoalCard(Map<String, dynamic> data, dynamic language) {
    const dailyGoal = 30;
    final completed = _toInt(data['today_questions']);
    final progress = (completed / dailyGoal).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.tk.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.flag_rounded, color: context.tk.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  language.text(hi: 'आज का अध्ययन लक्ष्य', en: "Today's Study Goal"),
                  style: TextStyle(
                    color: context.tk.primary,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                '$completed / $dailyGoal',
                style: TextStyle(
                  color: context.tk.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: context.tk.border,
              color: context.tk.accent,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            completed >= dailyGoal
                ? language.text(hi: 'आज का लक्ष्य पूरा हुआ!', en: "Today's goal completed!")
                : language.text(
                    hi: 'आज Submit किए गए टेस्ट में हल किए प्रश्न। लक्ष्य: 30 प्रश्न प्रतिदिन।',
                    en: 'Questions attempted in tests submitted today. Daily target: 30 questions.',
                  ),
            style: TextStyle(color: context.tk.textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }



  Widget _homeActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onTap,
  }) {
    return Material(
      color: context.tk.surface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: context.tk.border),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: context.tk.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: context.tk.primary),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: context.tk.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: context.tk.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                actionLabel,
                style: TextStyle(
                  color: context.tk.accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.tk.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickStartCard(dynamic language) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.tk.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            language.text(hi: 'त्वरित अभ्यास', en: 'Quick Access'),
            style: TextStyle(
              color: context.tk.primary,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            language.text(
              hi: 'अपनी तैयारी के अनुसार अभ्यास का प्रकार चुनें।',
              en: 'Choose a practice category to continue.',
            ),
            style: TextStyle(color: context.tk.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 2.45,
            children: [
              _quickAccessTile(
                icon: Icons.history_edu_rounded,
                title: language.text(hi: 'PYQ', en: 'PYQ'),
                subtitle: language.text(hi: 'पिछले वर्षों के प्रश्न', en: 'Previous Year Questions'),
                onTap: () => _openTestCategory(
                  testType: 'pyq',
                  titleHindi: 'पिछले वर्षों के प्रश्न',
                  titleEnglish: 'Previous Year Questions',
                  descriptionHindi: 'पिछली परीक्षाओं के प्रश्नों का अभ्यास करें।',
                  descriptionEnglish: 'Practice questions from previous exams.',
                  icon: Icons.history_edu_rounded,
                ),
              ),
              _quickAccessTile(
                icon: Icons.fact_check_rounded,
                title: language.text(hi: 'MCQ Practice', en: 'MCQ Practice'),
                subtitle: language.text(hi: 'विषयवार अभ्यास', en: 'Topic-wise Practice'),
                onTap: () => _openTestCategory(
                  testType: 'practice_test',
                  titleHindi: 'MCQ अभ्यास',
                  titleEnglish: 'MCQ Practice',
                  descriptionHindi: 'विभिन्न विषयों के MCQ टेस्ट हल करें।',
                  descriptionEnglish: 'Solve MCQ tests across subjects.',
                  icon: Icons.fact_check_rounded,
                ),
              ),
              _quickAccessTile(
                icon: Icons.newspaper_rounded,
                title: language.text(hi: 'करेंट अफेयर्स', en: 'Current Affairs'),
                subtitle: language.text(hi: 'समसामयिक घटनाएँ', en: 'Latest Topics'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const CurrentAffairsScreen(),
                  ),
                ),
              ),
              _quickAccessTile(
                icon: Icons.today_rounded,
                title: language.text(hi: 'डेली क्विज', en: 'Daily Quiz'),
                subtitle: language.text(hi: 'रोज़ाना टेस्ट', en: 'Daily Test'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const DailyQuizScreen(),
                  ),
                ),
              ),
              _quickAccessTile(
                icon: Icons.auto_fix_high_rounded,
                title: language.text(hi: 'रिवीजन हब', en: 'Revision Hub'),
                subtitle: language.text(hi: 'गलत व छूटे प्रश्न', en: 'Wrong & Skipped'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const RevisionScreen(),
                  ),
                ),
              ),
              _quickAccessTile(
                icon: Icons.bookmarks_rounded,
                title: language.text(hi: 'सेव प्रश्न', en: 'Saved Questions'),
                subtitle: language.text(hi: 'बुकमार्क संग्रह', en: 'Bookmarked Qs'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const SavedQuestionsScreen(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Category screen खोलने के लिए एक साझा navigation method।
  void _openTestCategory({
    required String testType,
    required String titleHindi,
    required String titleEnglish,
    required String descriptionHindi,
    required String descriptionEnglish,
    required IconData icon,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TestCategoryScreen(
          testType: testType,
          titleHindi: titleHindi,
          titleEnglish: titleEnglish,
          descriptionHindi: descriptionHindi,
          descriptionEnglish: descriptionEnglish,
          icon: icon,
        ),
      ),
    );
  }

  Widget _quickAccessTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: context.tk.background,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              Icon(icon, color: context.tk.primary, size: 23),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.tk.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.tk.textSecondary,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  color: context.tk.accent, size: 17),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dashboardError(dynamic language) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 48, color: context.tk.textMuted),
            const SizedBox(height: 12),
            Text(
              language.text(
                hi: 'Dashboard का Data लोड नहीं हो सका।',
                en: 'Could not load dashboard data.',
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
            onPressed: _refreshDashboard,
              icon: Icon(Icons.refresh),
              label: Text(language.text(hi: 'Retry करें', en: 'Retry')),
            ),
          ],
        ),
      ),
    );
  }

  // Student का नाम और तैयारी का Welcome Card
  Widget _welcomeCard(Map<String, dynamic> data, dynamic language) {
    final name = (data['student_name'] as String? ?? '').trim();
    final displayName = name.isEmpty
        ? language.text(hi: 'विद्यार्थी', en: 'Student')
        : name;
    final streak = _toInt(data['current_streak']);
    final todayTests = _toInt(data['today_tests']);
    final todayQuestions = _toInt(data['today_questions']);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            context.tk.header,
            context.tk.header,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            language.text(
              hi: 'नमस्कार, $displayName!',
              en: 'Welcome, $displayName!',
            ),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            language.text(
              hi: 'आज की तैयारी, कल की सफलता।',
              en: 'Prepare today, succeed tomorrow.',
            ),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_fire_department_rounded,
                      size: 16,
                      color: context.tk.accent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      language.text(
                        hi: 'Streak: $streak दिन',
                        en: 'Streak: $streak d',
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.today_rounded,
                      size: 15,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      language.text(
                        hi: 'आज: $todayTests टेस्ट • $todayQuestions प्रश्न',
                        en: 'Today: $todayTests tests • $todayQuestions Qs',
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: () => _setSelectedTab(1),
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.tk.accent,
                  foregroundColor: Colors.white,
                ),
                label: Text(
                  language.text(hi: 'अभ्यास शुरू करें', en: 'Start Practicing'),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RevisionScreen()),
                  );
                  _refreshDashboard();
                },
                icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                ),
                label: Text(
                  language.text(hi: 'रिवीजन करें', en: 'Revision'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: context.tk.primary,
      ),
    );
  }

  // चार मुख्य Performance Metrics
  Widget _performanceGrid(Map<String, dynamic> data, dynamic language) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.75,
      children: [
        _metricCard(
          language.text(hi: 'कुल टेस्ट', en: 'Total Tests'),
          '${data['total_tests'] ?? 0}',
          Icons.assignment_turned_in_outlined,
        ),
        _metricCard(
          language.text(hi: 'औसत स्कोर', en: 'Average Score'),
          '${_toDouble(data['average_percentage']).toStringAsFixed(1)}%',
          Icons.trending_up_rounded,
        ),
        _metricCard(
          language.text(hi: 'Accuracy', en: 'Accuracy'),
          '${_toDouble(data['accuracy']).toStringAsFixed(1)}%',
          Icons.gps_fixed_rounded,
        ),
        _metricCard(
          language.text(hi: 'Attempted प्रश्न', en: 'Attempted Questions'),
          '${data['attempted_questions'] ?? 0}',
          Icons.edit_note_rounded,
        ),
      ],
    );
  }

  Widget _metricCard(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: context.tk.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: context.tk.primarySoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: context.tk.primary, size: 23),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: context.tk.primary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: context.tk.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Study Streak और पिछले सात दिनों की Activity
  Widget _studyStreakCard(Map<String, dynamic> data, dynamic language) {
    final activity =
        data['daily_activity'] as Map<DateTime, Map<String, int>>? ?? {};
    final days = data['last_seven_days'] as List<DateTime>? ?? [];
    final maxTests = days.fold<int>(1, (maximum, day) {
      final count = activity[day]?['tests'] ?? 0;
      return count > maximum ? count : maximum;
    });

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.tk.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                color: context.tk.accent,
                size: 28,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  language.text(
                    hi: 'आपकी Study Streak',
                    en: 'Your Study Streak',
                  ),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: context.tk.primary,
                  ),
                ),
              ),
              Text(
                '${data['current_streak'] ?? 0} ${language.text(hi: 'दिन', en: 'days')}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: context.tk.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            language.text(
              hi: 'सबसे लंबी Streak: ${data['longest_streak'] ?? 0} दिन  •  Active Days: ${data['active_days'] ?? 0}',
              en: 'Longest streak: ${data['longest_streak'] ?? 0} days  •  Active days: ${data['active_days'] ?? 0}',
            ),
            style: TextStyle(fontSize: 12, color: context.tk.textSecondary),
          ),
          const SizedBox(height: 17),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: days.map((day) {
              final count = activity[day]?['tests'] ?? 0;
              final isActive = count > 0;
              final height = isActive ? 14.0 + (count / maxTests) * 28 : 8.0;

              return Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 44,
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        height: height,
                        width: 18,
                        decoration: BoxDecoration(
                          color: isActive
                              ? context.tk.accent
                              : context.tk.border,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _weekdayLabel(day.weekday, language),
                      style: TextStyle(
                        fontSize: 10,
                        color: context.tk.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  String _weekdayLabel(int weekday, dynamic language) {
    const hindi = ['सोम', 'मंगल', 'बुध', 'गुरु', 'शुक्र', 'शनि', 'रवि'];
    const english = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return language.isHindi ? hindi[weekday - 1] : english[weekday - 1];
  }

  // प्रत्येक Exam की Attempts और Average Percentage दिखाएँ

  // हाल के पाँच Submitted Test Results
  Widget _recentResults(Map<String, dynamic> data, dynamic language) {
    final recent = data['recent_attempts'] as List<dynamic>? ?? [];

    if (recent.isEmpty) {
      return _emptyMessage(
        language.text(
          hi: 'अभी कोई Test Result उपलब्ध नहीं है।',
          en: 'No test results available yet.',
        ),
      );
    }

    return Column(
      children: recent.map((item) {
        final attempt = Map<String, dynamic>.from(item as Map);
        final obtained = _toDouble(attempt['obtained_marks']);
        final total = _toDouble(attempt['total_marks']);
        final dateValue = attempt['submitted_at'] ?? attempt['started_at'];
        final dateText = dateValue == null
            ? ''
            : _formatDate(DateTime.parse(dateValue.toString()).toLocal());

        return Container(
          margin: const EdgeInsets.only(bottom: 9),
          decoration: BoxDecoration(
            color: context.tk.surface,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: context.tk.border),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: context.tk.primarySoft,
              child: Icon(
                Icons.assignment_turned_in_rounded,
                color: context.tk.primary,
              ),
            ),
            // लंबे Test Name को दो Lines तक दिखाएँ और भाषा के अनुसार Title चुनें
            title: Text(
              () {
                final hi = (attempt['test_title_hi'] ?? '').toString().trim();
                final fallback = (attempt['test_title'] ?? '').toString().trim();
                final en = (attempt['test_title_en'] ?? '').toString().trim();
                if (hi.isNotEmpty) return hi;
                if (fallback.isNotEmpty) return fallback;
                return en.isNotEmpty ? en : 'Test';
              }(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, height: 1.2),
            ),
            subtitle: Text(dateText),
            trailing: Text(
              '${obtained.toStringAsFixed(2)} / ${total.toStringAsFixed(2)}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: obtained < 0 ? context.tk.error : context.tk.primary,
              ),
            ),
            // जिस Attempt पर Tap किया है, उसी का Result खोलें
            onTap: () {
              final hi = (attempt['test_title_hi'] ?? '').toString().trim();
              final fallback = (attempt['test_title'] ?? '').toString().trim();
              final en = (attempt['test_title_en'] ?? '').toString().trim();
              final localizedTitle = hi.isNotEmpty
                  ? hi
                  : (fallback.isNotEmpty ? fallback : (en.isNotEmpty ? en : 'Test'));
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ResultScreen(
                    attemptId: attempt['id'] as String,
                    testTitle: localizedTitle,
                  ),
                ),
              );
            },
          ),
        );
      }).toList(),
    );
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Widget _emptyMessage(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Text(message, style: TextStyle(color: context.tk.textSecondary)),
    );
  }

  // प्रत्येक परीक्षा का Card
  // PYQ के वास्तविक Exam Name/Year के आधार पर प्रगति दिखाएँ।

  Widget examCard(Map<String, dynamic> exam) {
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(15),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 15,
            vertical: 7,
          ),
          leading: Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: context.tk.primarySoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              exam['icon'] as IconData,
              color: context.tk.primary,
            ),
          ),
          title: Text(
            exam['name'] as String,
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text(exam['sub'] as String),
          trailing: Icon(Icons.arrow_forward_ios_rounded, size: 16),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ExamDetailScreen(
                  examId: exam['id'] as String,
                  examName: exam['name'],
                  description: exam['sub'],
                  testCount: exam['tests'],
                  icon: exam['icon'],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // दैनिक अभ्यास का सुझाव (हर दिन बदलता हुआ + टैप पर अगला सुझाव)
  Widget _studyTip(dynamic language) {
    const tips = [
      (
        hi: 'रोज़ कम से कम 1 डेली क्विज दें और अपनी Study Streak बनाए रखें।',
        en: 'Attempt at least 1 Daily Quiz every day to keep your study streak alive.',
      ),
      (
        hi: 'हर टेस्ट के बाद रिवीजन हब में गलत प्रश्नों को दोबारा हल करें — यही स्कोर बढ़ाता है।',
        en: 'Re-solve wrong questions in Revision Hub after every test — that drives score growth.',
      ),
      (
        hi: 'नेगेटिव मार्किंग वाले पेपर में तुक्का न लगाएँ; पहले पक्के प्रश्न हल करें।',
        en: 'Avoid guessing in negative-marking papers; lock in your certain answers first.',
      ),
      (
        hi: 'कठिन और महत्वपूर्ण प्रश्नों को बुकमार्क करें ताकि परीक्षा से पहले त्वरित रिवीजन हो सके।',
        en: 'Bookmark tricky questions so you can do rapid revision right before the exam.',
      ),
      (
        hi: 'पिछले वर्षों के प्रश्न (PYQ) हल करने से परीक्षा पैटर्न और महत्वपूर्ण टॉपिक साफ होते हैं।',
        en: 'Solving PYQ papers reveals real exam patterns and high-weightage topics.',
      ),
      (
        hi: 'एनालिटिक्स में अपने सबसे कमजोर विषय की पहचान करें और आज उसी के 15 प्रश्न हल करें।',
        en: 'Check Analytics for your weakest subject and practice 15 focused questions today.',
      ),
      (
        hi: 'तेज़ गति से ज़्यादा सटीकता (Accuracy) मायने रखती है — हर विकल्प ध्यान से पढ़ें।',
        en: 'Accuracy beats blind speed — read every option carefully before locking your choice.',
      ),
    ];

    final index = (DateTime.now().day + _tipOffset) % tips.length;
    final tip = tips[index];

    return Material(
      color: context.tk.goldSoft,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: _advanceStudyTip,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Icon(
                Icons.lightbulb_outline_rounded,
                color: context.tk.accent,
                size: 26,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      language.text(hi: 'आज की तैयारी टिप', en: 'Daily Study Tip'),
                      style: TextStyle(
                        color: context.tk.accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      language.text(hi: tip.hi, en: tip.en),
                      style: TextStyle(
                        color: context.tk.warning,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: context.tk.accent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
