part of '../exam_detail_screen.dart';

class SubjectCatalogScreen extends StatefulWidget {
  const SubjectCatalogScreen({super.key});

  @override
  State<SubjectCatalogScreen> createState() => _SubjectCatalogScreenState();
}

class _SubjectCatalogScreenState extends State<SubjectCatalogScreen> {
  final SupabaseClient supabase = Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> subjectsFuture;
  // Search TextField का वास्तविक टेक्स्ट नियंत्रित करने के लिए Controller।
  final TextEditingController searchController = TextEditingController();
  // बहुत सारे Subjects में नाम से जल्दी खोजने के लिए
  String searchQuery = '';

  @override
  void initState() {
    super.initState();
    subjectsFuture = loadSubjectCatalog();
  }

  @override
  void dispose() {
    // Screen बंद होने पर Controller की memory release करें।
    searchController.dispose();
    super.dispose();
  }

  // सभी Active Subjects लाकर समान नाम वाले Subjects को समूह में रखें।
  Future<List<Map<String, dynamic>>> loadSubjectCatalog() async {
    final rows = await supabase
        .from('subjects')
        .select('id, name, description, sort_order')
        .eq('is_active', true)
        .order('sort_order')
        .order('name');

    final subjects = List<Map<String, dynamic>>.from(rows);
    final Map<String, Map<String, dynamic>> grouped = {};
    for (final subject in subjects) {
      final name = subject['name']?.toString().trim() ?? '';
      final key = name.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      if (key.isEmpty) continue;

      final group = grouped.putIfAbsent(key, () => {
        'name': name,
        'description': subject['description']?.toString() ?? '',
        'records': <Map<String, dynamic>>[],
      });

      (group['records'] as List<Map<String, dynamic>>).add(subject);
    }

    final result = grouped.values.toList()
      ..sort((a, b) => (a['name'] as String).toLowerCase()
          .compareTo((b['name'] as String).toLowerCase()));
    return result;
  }

  // एक ही नाम वाले Subject के सभी पुराने Exam-wise records को एक साथ खोलें।
  // विद्यार्थी को Exam चुनने की जरूरत नहीं होगी और किसी पुराने Topic का डेटा छूटेगा नहीं।
  void openSubject(Map<String, dynamic> group) {
    final records = group['records'] as List<Map<String, dynamic>>;
    final subjectIds = records
        .map((record) => record['id'].toString())
        .toSet()
        .toList();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TopicSelectionScreen(
          subjectId: subjectIds.first,
          subjectIds: subjectIds,
          subjectName: group['name'].toString(),
        ),
      ),
    );
  }

  // Subjects Catalogue का Refreshable और Responsive UI
  @override
  Widget build(BuildContext context) {
    final language = LanguageService.of(context);
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: subjectsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        if (snapshot.hasError) {
          return _subjectState(
            icon: Icons.cloud_off_rounded,
            title: language.text(
              hi: 'विषय लोड नहीं हो सके',
              en: 'Could not load subjects',
            ),
            message: language.text(
              hi: 'इंटरनेट कनेक्शन जाँचें और दोबारा प्रयास करें।',
              en: 'Please check your connection and try again.',
            ),
            actionLabel: language.text(hi: 'दोबारा प्रयास', en: 'Retry'),
            onAction: _refreshSubjects,
          );
        }

        final subjects = snapshot.data ?? [];
        final query = searchQuery.trim().toLowerCase();
        final filteredSubjects = subjects.where((subject) {
          final name = subject['name']?.toString().toLowerCase() ?? '';
          final description =
              subject['description']?.toString().toLowerCase() ?? '';
          return name.contains(query) || description.contains(query);
        }).toList();

        return RefreshIndicator(
          onRefresh: _refreshSubjects,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              // Screen Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [this.context.tk.primary, this.context.tk.primary],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      height: 42,
                      width: 42,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.menu_book_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            language.text(
                              hi: 'अपने विषय चुनें',
                              en: 'Choose Your Subject',
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            language.text(
                              hi: '${subjects.length} विषय उपलब्ध',
                              en: '${subjects.length} Subjects Available',
                            ),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 13),

              // Search Field
              TextField(
                controller: searchController,
                onChanged: (value) => setState(() => searchQuery = value),
                decoration: InputDecoration(
                  hintText: language.text(
                    hi: 'विषय खोजें...',
                    en: 'Search subjects...',
                  ),
                  prefixIcon: Icon(Icons.search_rounded),
                  suffixIcon: searchQuery.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            // Search state के साथ TextField का visible text भी साफ करें।
                            searchController.clear();
                            setState(() => searchQuery = '');
                          },
                          icon: Icon(Icons.close_rounded),
                        ),
                  filled: true,
                  fillColor: context.tk.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: this.context.tk.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: this.context.tk.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: this.context.tk.primary,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      'All Subjects',
                      style: TextStyle(
                        color: this.context.tk.primary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    '${filteredSubjects.length} found',
                    style: TextStyle(
                      color: this.context.tk.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              if (subjects.isEmpty)
                _subjectState(
                  icon: Icons.menu_book_outlined,
                  title: 'अभी कोई विषय उपलब्ध नहीं है',
                  message: 'नए Subjects उपलब्ध होने पर यहाँ दिखाई देंगे।',
                )
              else if (filteredSubjects.isEmpty)
                _subjectState(
                  icon: Icons.search_off_rounded,
                  title: 'कोई विषय नहीं मिला',
                  message: 'Search का नाम बदलकर फिर से प्रयास करें।',
                  actionLabel: 'Clear Search',
                  onAction: () {
                    // Empty-result state से भी Search TextField साफ करें।
                    searchController.clear();
                    setState(() => searchQuery = '');
                  },
                )
              else
                ...filteredSubjects.map((subject) {
                  final name = subject['name']?.toString() ?? '';
                  final description =
                      subject['description']?.toString().trim() ?? '';
                  final subtitle = description.isNotEmpty
                      ? description
                      : 'Topics और Practice Tests देखें';

                  return _subjectCard(
                    name: name,
                    subtitle: subtitle,
                    onTap: () => openSubject(subject),
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  // Pull-to-refresh पर Subject List दोबारा लोड करें।
  Future<void> _refreshSubjects() async {
    final future = loadSubjectCatalog();
    setState(() { subjectsFuture = future; });
    await future;
  }

  // Loading Error और Empty Search के लिए एक समान State UI।
  Widget _subjectState({
    required IconData icon,
    required String title,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 12),
      child: Column(
        children: [
          Icon(icon, size: 48, color: context.tk.textMuted),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.tk.primary,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,            style: TextStyle(color: context.tk.textSecondary),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: Icon(Icons.refresh_rounded),
              label: Text(actionLabel),
            ),
          ],
        ],
      ),
    );
  }

  // Subject Card: साफ नाम, विवरण और स्पष्ट Navigation संकेत।
  Widget _subjectCard({
    required String name,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: context.tk.border),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(15),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: context.tk.primarySoft,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.menu_book_rounded,
                    color: context.tk.primary,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.tk.primary,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.tk.textSecondary,
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: context.tk.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// TestKosh: Exam → Subject → Topic → Test
/// Student को केवल Active Subjects, Topics और Published Tests दिखेंगे।
