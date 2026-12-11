import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'testkosh_theme.dart';

import '../services/language_service.dart';
import 'test_instructions_screen.dart';

/// TestKosh: Subject-first catalogue
/// समान नाम वाले Subjects को एक ही कार्ड में दिखाएँ, पुराने Exam records सुरक्षित रखें।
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
    setState(() => subjectsFuture = future);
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
class ExamDetailScreen extends StatefulWidget {
  final String examId;
  final String examName;
  final String description;
  final int testCount;
  final IconData icon;

  const ExamDetailScreen({
    super.key,
    required this.examId,
    required this.examName,
    required this.description,
    required this.testCount,
    required this.icon,
  });

  @override
  State<ExamDetailScreen> createState() => _ExamDetailScreenState();
}

class _ExamDetailScreenState extends State<ExamDetailScreen> {
  final SupabaseClient supabase = Supabase.instance.client;

  late Future<List<Map<String, dynamic>>> subjectsFuture;

  @override
  void initState() {
    super.initState();
    subjectsFuture = loadSubjects();
  }

  // Exam के Active Subjects लोड करें।
  Future<List<Map<String, dynamic>>> loadSubjects() async {
    final response = await supabase
        .from('subjects')
        .select('id, name, description, sort_order')
        .eq('exam_id', widget.examId)
        .eq('is_active', true)
        .order('sort_order')
        .order('name');

    return List<Map<String, dynamic>>.from(response);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.examName), elevation: 0),
      body: Column(
        children: [
          _ExamHeader(
            examName: widget.examName,
            description: widget.description,
            icon: widget.icon,
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: subjectsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return _ErrorView(
                    message: 'Subjects load नहीं हो पाए।',
                    onRetry: () {
                      setState(() {
                        subjectsFuture = loadSubjects();
                      });
                    },
                  );
                }

                final subjects = snapshot.data ?? [];

                if (subjects.isEmpty) {
                  return const _EmptyView(
                    title: 'No Subjects Available',
                    subtitle: 'इस Exam के Subjects अभी उपलब्ध नहीं हैं।',
                  );
                }

                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const _SectionHeading(
                      title: 'Choose Your Subject',
                      subtitle: 'अपना विषय चुनें',
                    ),
                    const SizedBox(height: 14),
                    ...List.generate(subjects.length, (index) {
                      final subject = subjects[index];

                      return _BrowseCard(
                        icon: Icons.menu_book_rounded,
                        title: subject['name']?.toString() ?? '',
                        subtitle:
                            subject['description']?.toString() ??
                            'Explore topics and practice tests',
                        index: index + 1,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TopicSelectionScreen(
                                subjectId: subject['id'].toString(),
                                subjectName: subject['name'].toString(),
                              ),
                            ),
                          );
                        },
                      );
                    }),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// ------------------------------------------------------------
/// STEP 2: SUBJECT → TOPIC
/// ------------------------------------------------------------
class TopicSelectionScreen extends StatefulWidget {
  final String subjectId;
  final List<String> subjectIds;
  final String subjectName;

  const TopicSelectionScreen({
    super.key,
    required this.subjectId,
    this.subjectIds = const [],
    required this.subjectName,
  });

  // पुराने navigation calls में subjectIds न मिलने पर एक Subject ID इस्तेमाल करें।
  List<String> get allSubjectIds =>
      subjectIds.isEmpty ? [subjectId] : subjectIds;

  @override
  State<TopicSelectionScreen> createState() => _TopicSelectionScreenState();
}

class _TopicSelectionScreenState extends State<TopicSelectionScreen> {
  final SupabaseClient supabase = Supabase.instance.client;

  late Future<List<Map<String, dynamic>>> topicsFuture;
  // Topic List में Search करने के लिए
  String searchQuery = '';
  // Clear बटन दबाने पर TextField का वास्तविक text भी साफ़ करें।
  final TextEditingController searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    topicsFuture = loadTopics();
  }

  // एक नाम वाले Subject के सभी Exam-wise records के Topics एक साथ लाएँ।
  // समान नाम वाले Topics को एक कार्ड में समूहित करें।
  Future<List<Map<String, dynamic>>> loadTopics() async {
    final response = await supabase
        .from('topics')
        .select('id, subject_id, name, description, sort_order')
        .inFilter('subject_id', widget.allSubjectIds)
        .eq('is_active', true)
        .order('sort_order')
        .order('name');

    final Map<String, Map<String, dynamic>> grouped = {};
    for (final row in response as List<dynamic>) {
      final topic = Map<String, dynamic>.from(row as Map);
      final name = topic['name']?.toString().trim() ?? '';
      final key = name.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      if (key.isEmpty) continue;

      final group = grouped.putIfAbsent(key, () => {
        'name': name,
        'description': topic['description']?.toString() ?? '',
        'sort_order': topic['sort_order'] ?? 0,
        'topic_ids': <String>[],
      });
      final ids = group['topic_ids'] as List<String>;
      final id = topic['id'].toString();
      if (!ids.contains(id)) ids.add(id);
    }

    final topics = grouped.values.toList()
      ..sort((a, b) {
        final order = ((a['sort_order'] as num?)?.toInt() ?? 0)
            .compareTo((b['sort_order'] as num?)?.toInt() ?? 0);
        return order != 0
            ? order
            : (a['name'] as String).toLowerCase().compareTo(
                (b['name'] as String).toLowerCase(),
              );
      });
    return topics;
  }

  @override
  void dispose() {
    // Screen बंद होने पर Search Controller की memory release करें।
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final navy = this.context.tk.primary;
    final orange = this.context.tk.accent;

    return Scaffold(
      backgroundColor: this.context.tk.background,
      appBar: AppBar(
        title: Text('Topics / टॉपिक्स'),
        backgroundColor: context.tk.surface,
        foregroundColor: navy,
        elevation: 0,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: topicsFuture,
        builder: (context, snapshot) {
          final language = LanguageService.of(context);
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _ErrorView(
              message: language.text(
                hi: 'टॉपिक लोड नहीं हो पाए। इंटरनेट जाँचें और दोबारा प्रयास करें।',
                en: 'Could not load topics. Check your connection and retry.',
              ),
              onRetry: () {
                setState(() {
                  topicsFuture = loadTopics();
                });
              },
            );
          }

          final topics = snapshot.data ?? [];
          if (topics.isEmpty) {
            return _EmptyView(
              title: language.text(
                hi: 'अभी कोई टॉपिक नहीं है',
                en: 'No Topics Available',
              ),
              subtitle: language.text(
                hi: 'इस विषय में टॉपिक अभी उपलब्ध नहीं हैं।',
                en: 'Topics for this subject are not available yet.',
              ),
            );
          }

          final query = searchQuery.trim().toLowerCase();
          final filteredTopics = topics.where((topic) {
            final name = topic['name']?.toString().toLowerCase() ?? '';
            final description =
                topic['description']?.toString().toLowerCase() ?? '';
            return name.contains(query) || description.contains(query);
          }).toList();

          return RefreshIndicator(
            onRefresh: () async {
              final next = loadTopics();
              setState(() => topicsFuture = next);
              await next;
            },
            child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              // Subject का compact header और उपलब्ध Topics की संख्या।
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [navy, this.context.tk.primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          height: 38,
                          width: 38,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            Icons.menu_book_rounded,
                            color: Colors.white,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.subjectName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.topic_outlined,
                          color: orange,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          language.text(
                            hi: '${topics.length} टॉपिक उपलब्ध',
                            en: '${topics.length} Topics Available',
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
              const SizedBox(height: 18),

              // Search field: Controller के साथ Clear बटन पूरी तरह काम करेगा।
              TextField(
                controller: searchController,
                onChanged: (value) => setState(() => searchQuery = value),
                decoration: InputDecoration(
                  hintText: language.text(
                    hi: 'टॉपिक खोजें...',
                    en: 'Search topics...',
                  ),
                  prefixIcon: Icon(Icons.search_rounded, color: navy),
                  suffixIcon: searchQuery.isEmpty
                      ? null
                      : IconButton(
                          tooltip: language.text(hi: 'साफ करें', en: 'Clear search'),
                          onPressed: () {
                            searchController.clear();
                            setState(() => searchQuery = '');
                          },
                          icon: const Icon(Icons.close_rounded),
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
                    borderSide: BorderSide(color: navy, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      language.text(
                        hi: 'उपलब्ध टॉपिक',
                        en: 'Available Topics',
                      ),
                      style: TextStyle(
                        color: navy,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    language.text(
                      hi: '${filteredTopics.length} मिले',
                      en: '${filteredTopics.length} found',
                    ),
                    style: TextStyle(
                      color: this.context.tk.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              if (filteredTopics.isEmpty)
                _EmptyView(
                  title: language.text(
                    hi: 'कोई टॉपिक नहीं मिला',
                    en: 'No matching topics',
                  ),
                  subtitle: language.text(
                    hi: 'खोज का शब्द बदलें या साफ करके सभी टॉपिक देखें।',
                    en: 'Try another search term or clear search to view all topics.',
                  ),
                )
              else
                ...List.generate(filteredTopics.length, (index) {
                  final topic = filteredTopics[index];
                  final topicIds = topic['topic_ids'] as List<String>;
                  final description =
                      topic['description']?.toString().trim() ?? '';

                  return _BrowseCard(
                    icon: Icons.topic_rounded,
                    title: topic['name']?.toString() ?? '',
                    subtitle: description.isNotEmpty
                        ? description
                        : 'इस Topic के Practice Tests देखें',
                    index: index + 1,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TopicTestsScreen(
                            subjectId: widget.subjectId,
                            subjectIds: widget.allSubjectIds,
                            subjectName: widget.subjectName,
                            topicId: topicIds.first,
                            topicIds: topicIds,
                            topicName: topic['name'].toString(),
                          ),
                        ),
                      );
                    },
                  );
                }),
            ],
          ),
          );
        },
      ),
    );
  }
}

/// STEP 3: TOPIC → PUBLISHED TESTS
/// ------------------------------------------------------------
class TopicTestsScreen extends StatefulWidget {
  final String subjectId;
  final List<String> subjectIds;
  final String subjectName;
  final String topicId;
  final List<String> topicIds;
  final String topicName;

  const TopicTestsScreen({
    super.key,
    required this.subjectId,
    this.subjectIds = const [],
    required this.subjectName,
    required this.topicId,
    this.topicIds = const [],
    required this.topicName,
  });

  List<String> get allSubjectIds =>
      subjectIds.isEmpty ? [subjectId] : subjectIds;
  List<String> get allTopicIds =>
      topicIds.isEmpty ? [topicId] : topicIds;

  @override
  State<TopicTestsScreen> createState() => _TopicTestsScreenState();
}

class _TopicTestsScreenState extends State<TopicTestsScreen> {
  final SupabaseClient supabase = Supabase.instance.client;

  late Future<List<Map<String, dynamic>>> testsFuture;

  // Student अपनी तैयारी के अनुसार PYQ, Practice या Mixed चुन सकता है।
  String selectedTestType = 'all';
  String selectedAttemptFilter = 'all';
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    testsFuture = loadTopicTests();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // चुने हुए Subject और Topic के सभी Published Tests खोजें।
  // Test को Exam ID से सीमित नहीं करते; उसका संबंध प्रश्नों के Subject/Topic से तय होगा।
  // नई PYQ Metadata columns न होने पर पुराने schema से fallback करें।
  Future<List<Map<String, dynamic>>> loadTopicTests() async {
    List<Map<String, dynamic>> questions;

    try {
      final response = await supabase
          .from('questions')
          .select(
            'test_id, subject_id, topic_id, question_origin, '
            'original_exam_name, original_exam_year',
          )
          .inFilter('subject_id', widget.allSubjectIds)
          .inFilter('topic_id', widget.allTopicIds)
          .eq('is_active', true);
      questions = List<Map<String, dynamic>>.from(response);
    } catch (error) {
      final message = error.toString().toLowerCase();
      if (!message.contains('question_origin') &&
          !message.contains('original_exam') &&
          !message.contains('schema cache') &&
          !message.contains('column')) {
        rethrow;
      }

      final response = await supabase
          .from('questions')
          .select('test_id, subject_id, topic_id')
          .inFilter('subject_id', widget.allSubjectIds)
          .inFilter('topic_id', widget.allTopicIds)
          .eq('is_active', true);
      questions = List<Map<String, dynamic>>.from(response);
    }

    if (questions.isEmpty) return [];

    final testIds = questions
        .map((question) => question['test_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    if (testIds.isEmpty) return [];

    List<Map<String, dynamic>> allTests;
    try {
      final response = await supabase
          .from('tests')
          .select(
            'id, title, description, duration_minutes, '
            'total_questions, total_marks, negative_marking, '
            'negative_marks, price, test_type',
          )
          .inFilter('id', testIds)
          .eq('is_published', true)
          .order('created_at');
      allTests = List<Map<String, dynamic>>.from(response);
    } catch (error) {
      final message = error.toString().toLowerCase();
      if (!message.contains('test_type') &&
          !message.contains('schema cache') &&
          !message.contains('column')) {
        rethrow;
      }

      final response = await supabase
          .from('tests')
          .select(
            'id, title, description, duration_minutes, '
            'total_questions, total_marks, negative_marking, '
            'negative_marks, price',
          )
          .inFilter('id', testIds)
          .eq('is_published', true)
          .order('created_at');
      allTests = List<Map<String, dynamic>>.from(response);
    }

    // पहले मिले Test IDs के सभी Active Questions दोबारा लें।
    // इससे किसी दूसरे Topic के प्रश्न वाले Test को गलत Topic में नहीं दिखाया जाएगा।
    List<Map<String, dynamic>> allTestQuestions;
    try {
      final response = await supabase
          .from('questions')
          .select(
            'test_id, subject_id, topic_id, question_origin, '
            'original_exam_name, original_exam_year',
          )
          .inFilter('test_id', testIds)
          .eq('is_active', true);
      allTestQuestions = List<Map<String, dynamic>>.from(response);
    } catch (error) {
      final message = error.toString().toLowerCase();
      if (!message.contains('question_origin') &&
          !message.contains('original_exam') &&
          !message.contains('schema cache') &&
          !message.contains('column')) {
        rethrow;
      }
      final response = await supabase
          .from('questions')
          .select('test_id, subject_id, topic_id')
          .inFilter('test_id', testIds)
          .eq('is_active', true);
      allTestQuestions = List<Map<String, dynamic>>.from(response);
    }

    final Map<String, List<Map<String, dynamic>>> grouped = {};
    for (final question in allTestQuestions) {
      final id = question['test_id']?.toString() ?? '';
      if (id.isEmpty) continue;
      grouped.putIfAbsent(id, () => []);
      grouped[id]!.add(question);
    }

    final List<Map<String, dynamic>> matchingTests = [];
    for (final test in allTests) {
      final testQuestions = grouped[test['id'].toString()] ?? [];
      if (testQuestions.isEmpty) continue;

      // Test तभी दिखेगा जब उसके सभी Active Questions इसी Subject और Topic समूह में हों।
      final allQuestionsMatch = testQuestions.every((question) =>
          widget.allSubjectIds.contains(question['subject_id']?.toString()) &&
          widget.allTopicIds.contains(question['topic_id']?.toString()));

      if (!allQuestionsMatch) continue;

      // PYQ और Mixed Tests में मूल परीक्षा का नाम/वर्ष दिखाएँ।
      final pyqLabels = testQuestions
          .where((question) => question['question_origin'] == 'pyq')
          .map((question) {
            final examName =
                question['original_exam_name']?.toString().trim() ?? '';
            final examYear = question['original_exam_year']?.toString() ?? '';
            if (examName.isEmpty) return '';
            return examYear.isEmpty ? examName : '$examName $examYear';
          })
          .where((label) => label.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

      test['original_exam_labels'] = pyqLabels;
      matchingTests.add(test);
    }

    // Logged-in user ke submitted attempts load karein taaki Attempted badge dikhe.
    final user = supabase.auth.currentUser;
    final attemptedIds = <String>{};
    if (user != null && matchingTests.isNotEmpty) {
      try {
        final attemptRows = await supabase
            .from('test_attempts')
            .select('test_id')
            .eq('user_id', user.id)
            .eq('status', 'submitted')
            .inFilter(
              'test_id',
              matchingTests.map((t) => t['id'].toString()).toList(),
            );
        for (final row in attemptRows as List<dynamic>) {
          final id = (row as Map)['test_id']?.toString();
          if (id != null && id.isNotEmpty) attemptedIds.add(id);
        }
      } catch (_) {
        // Attempt status optional hai; fail hone par bhi tests list dikhegi.
      }
    }

    for (final test in matchingTests) {
      test['is_attempted'] = attemptedIds.contains(test['id'].toString());
    }

    return matchingTests;
  }

  // हर Practice Type के साथ उपलब्ध Tests की संख्या दिखाएँ।
  int _countForType(List<Map<String, dynamic>> tests, String type) {
    if (type == 'all') return tests.length;
    return tests.where((test) =>
        (test['test_type']?.toString() ?? 'unclassified') == type).length;
  }

  Widget _buildTestTypeChip(List<Map<String, dynamic>> tests, String value, String label) {
    final selected = selectedTestType == value;
    final count = _countForType(tests, value);
    return FilterChip(
      label: Text('$label ($count)'),
      selected: selected,
      showCheckmark: false,
      selectedColor: context.tk.primarySoft,
      backgroundColor: context.tk.surface,
      side: BorderSide(
        color: selected ? context.tk.primary : context.tk.border,
      ),
      labelStyle: TextStyle(
        color: selected ? context.tk.primary : context.tk.textSecondary,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      onSelected: (_) => setState(() => selectedTestType = value),
    );
  }

  String _testTypeLabel(dynamic value) {
    switch (value?.toString().toLowerCase()) {
      case 'pyq':
        return 'PREVIOUS YEAR';
      case 'practice':
      case 'practice_test':
        return 'PRACTICE';
      case 'mixed':
      case 'mixed_test':
        return 'MIXED TEST';
      case 'topic_test':
        return 'TOPIC TEST';
      case 'daily_quiz':
        return 'DAILY QUIZ';
      case 'current_affairs':
        return 'CURRENT AFFAIRS';
      case 'mock':
      case 'mock_test':
      case 'full_mock':
        return 'MOCK TEST';
      default:
        return 'GENERAL TEST';
    }
  }

  Color _testTypeBackground(dynamic value) {
    switch (value?.toString().toLowerCase()) {
      case 'pyq':
        return context.tk.primarySoft;
      case 'practice':
      case 'practice_test':
      case 'topic_test':
        return context.tk.successSoft;
      case 'mixed':
      case 'mixed_test':
      case 'daily_quiz':
      case 'current_affairs':
        return context.tk.goldSoft;
      default:
        return context.tk.surfaceSoft;
    }
  }

  void openTestInstructions(Map<String, dynamic> test) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TestInstructionsScreen(
          testId: test['id'].toString(),
          testTitle: test['title']?.toString() ?? 'Mock Test',
          examName: widget.subjectName,
          description: test['description']?.toString() ?? '',
          durationMinutes: (test['duration_minutes'] as num?)?.toInt() ?? 0,
          totalQuestions: (test['total_questions'] as num?)?.toInt() ?? 0,
          totalMarks: (test['total_marks'] as num?)?.toInt() ?? 0,
          negativeMarking: test['negative_marking'] == true,
          negativeMarks: (test['negative_marks'] as num?)?.toDouble() ?? 0,
          testType: test['test_type']?.toString() ?? '',
          originalExamLabels:
              (test['original_exam_labels'] as List<dynamic>?)
                      ?.map((label) => label.toString())
                      .toList() ??
                  const [],
        ),
      ),
    );
  }

  Future<void> _refreshTests() async {
    final future = loadTopicTests();
    setState(() => testsFuture = future);
    await future;
  }

  Widget _testMetric(IconData icon, String value, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: context.tk.textSecondary),
        const SizedBox(width: 5),
        Text(value, style: TextStyle(
          color: context.tk.primary, fontSize: 12, fontWeight: FontWeight.w700,
        )),
        const SizedBox(width: 3),
        Text(label, style: TextStyle(
          color: context.tk.textSecondary, fontSize: 11,
        )),
      ],
    );
  }

  Widget _buildTestCard(Map<String, dynamic> test) {
    final title = test['title']?.toString() ?? 'Mock Test';
    final description = test['description']?.toString().trim() ?? '';
    final type = test['test_type']?.toString() ?? 'unclassified';
    final questionCount = (test['total_questions'] as num?)?.toInt() ?? 0;
    final duration = (test['duration_minutes'] as num?)?.toInt() ?? 0;
    final marks = (test['total_marks'] as num?)?.toString() ?? '0';
    final negativeMarking = test['negative_marking'] == true;
    final negativeMarks = (test['negative_marks'] as num?)?.toDouble() ?? 0;
    final originalExamLabels =
        (test['original_exam_labels'] as List<dynamic>?)
                ?.where((label) => label.toString().isNotEmpty)
                .map((label) => label.toString())
                .toList() ??
            [];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.tk.border),
        boxShadow: [
          BoxShadow(
            color: context.tk.primary.withValues(alpha: 0.045),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openTestInstructions(test),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 42,
                      width: 42,
                      decoration: BoxDecoration(
                        color: context.tk.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.assignment_outlined,
                          color: context.tk.primary, size: 23),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.tk.primary, fontSize: 15,
                              fontWeight: FontWeight.w700, height: 1.3,
                            )),
                          const SizedBox(height: 7),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(
                                  color: _testTypeBackground(type),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(_testTypeLabel(type),
                                  style: TextStyle(
                                    color: context.tk.textSecondary, fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.35,
                                  )),
                              ),
                              if (test['is_attempted'] == true)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: context.tk.successSoft,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.check_circle_rounded,
                                          size: 12, color: context.tk.success),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Attempted',
                                        style: TextStyle(
                                          color: context.tk.success,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.arrow_forward_ios_rounded,
                        color: context.tk.textMuted, size: 15),
                  ],
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(description, maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.tk.textSecondary, fontSize: 12, height: 1.4,
                    )),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 14,
                  runSpacing: 9,
                  children: [
                    _testMetric(Icons.quiz_outlined, '$questionCount', 'Questions'),
                    _testMetric(Icons.timer_outlined, '$duration', 'Min'),
                    _testMetric(Icons.stars_outlined, marks, 'Marks'),
                  ],
                ),
                if (originalExamLabels.isNotEmpty) ...[
                  const SizedBox(height: 11),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: context.tk.background,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.history_edu_rounded,
                            color: context.tk.primary, size: 17),
                        const SizedBox(width: 7),
                        Expanded(child: Text(
                          'Original Exam: ${originalExamLabels.join(', ')}',
                          style: TextStyle(
                            color: context.tk.textSecondary, fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        )),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 13),
                Row(
                  children: [
                    Expanded(child: Text(
                      negativeMarking
                          ? 'Negative marking: -$negativeMarks per wrong answer'
                          : 'No negative marking',
                      style: TextStyle(
                        color: negativeMarking
                            ? context.tk.warning
                            : context.tk.success,
                        fontSize: 10, fontWeight: FontWeight.w600,
                      ),
                    )),
                    const SizedBox(width: 8),
                    Text('View Test', style: TextStyle(
                      color: context.tk.primary, fontSize: 12,
                      fontWeight: FontWeight.w700,
                    )),
                    const SizedBox(width: 4),
                    Icon(Icons.arrow_forward_rounded,
                        color: context.tk.accent, size: 17),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final navy = this.context.tk.primary;
    return Scaffold(
      backgroundColor: this.context.tk.background,
      appBar: AppBar(
        title: Text('Practice Tests / अभ्यास टेस्ट'),
        backgroundColor: context.tk.surface,
        foregroundColor: navy,
        elevation: 0,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: testsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ErrorView(
              message: 'Tests load नहीं हो पाए। Internet जाँचें और Retry करें।',
              onRetry: () => setState(() => testsFuture = loadTopicTests()),
            );
          }

          final tests = snapshot.data ?? [];
          final query = _searchQuery.trim().toLowerCase();
          final filteredTests = tests.where((test) {
            final type = test['test_type']?.toString() ?? 'unclassified';
            final matchesType = selectedTestType == 'all' || type == selectedTestType;
            final isAttempted = test['is_attempted'] == true;
            final matchesAttempt = selectedAttemptFilter == 'all' ||
                (selectedAttemptFilter == 'attempted' && isAttempted) ||
                (selectedAttemptFilter == 'unattempted' && !isAttempted);
            final title = (test['title'] ?? '').toString().toLowerCase();
            final desc = (test['description'] ?? '').toString().toLowerCase();
            final matchesSearch = query.isEmpty ||
                title.contains(query) ||
                desc.contains(query);
            return matchesType && matchesAttempt && matchesSearch;
          }).toList();

          final language = LanguageService.of(context);
          if (tests.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refreshTests,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                children: [
                  const SizedBox(height: 70),
                  Icon(Icons.assignment_late_outlined,
                      color: this.context.tk.textMuted, size: 54),
                  const SizedBox(height: 14),
                  Text(
                    language.text(
                      hi: 'अभी कोई टेस्ट उपलब्ध नहीं है',
                      en: 'No tests available yet',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: navy, fontSize: 17,
                        fontWeight: FontWeight.bold)),
                  const SizedBox(height: 7),
                  Text(
                    language.text(
                      hi: 'इस टॉपिक के प्रकाशित टेस्ट यहाँ दिखाई देंगे।',
                      en: 'Published tests for this topic will appear here.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: this.context.tk.textSecondary, height: 1.5)),
                  const SizedBox(height: 16),
                  Center(child: OutlinedButton.icon(
                    onPressed: _refreshTests,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(language.text(hi: 'रीफ्रेश करें', en: 'Refresh Tests')),
                  )),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: _refreshTests,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                // Subject और Topic का context header।
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [navy, this.context.tk.primary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.topicName, maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white,
                          fontSize: 17, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 3),
                      Text(widget.subjectName,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12)),
                      const SizedBox(height: 9),
                      Row(children: [
                        Icon(Icons.library_books_outlined,
                            color: this.context.tk.accent, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          language.text(
                            hi: '${tests.length} प्रकाशित टेस्ट उपलब्ध',
                            en: '${tests.length} Published Tests Available',
                          ),
                          style: const TextStyle(color: Colors.white,
                            fontSize: 12, fontWeight: FontWeight.w600)),
                      ]),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: InputDecoration(
                    hintText: language.text(
                      hi: 'टेस्ट खोजें...',
                      en: 'Search tests...',
                    ),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                    filled: true,
                    fillColor: context.tk.surface,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(color: this.context.tk.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(color: this.context.tk.border),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text('Choose Practice Type',
                  style: TextStyle(color: navy, fontSize: 17,
                      fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('अपनी तैयारी के अनुसार Test Type और Status चुनें',
                  style: TextStyle(color: this.context.tk.textSecondary, fontSize: 12)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 7,
                  runSpacing: 3,
                  children: [
                    _buildTestTypeChip(tests, 'all', 'All'),
                    _buildTestTypeChip(tests, 'pyq', 'PYQ'),
                    _buildTestTypeChip(tests, 'practice_test', 'Practice'),
                    _buildTestTypeChip(tests, 'mixed', 'Mixed'),
                    _buildTestTypeChip(tests, 'unclassified', 'Other'),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 7,
                  runSpacing: 4,
                  children: [
                    for (final option in const [
                      ('all', 'All Status'),
                      ('unattempted', 'Unattempted'),
                      ('attempted', 'Attempted'),
                    ])
                      ChoiceChip(
                        selected: selectedAttemptFilter == option.$1,
                        label: Text(option.$2),
                        visualDensity: VisualDensity.compact,
                        selectedColor: this.context.tk.primarySoft,
                        backgroundColor: this.context.tk.surface,
                        labelStyle: TextStyle(
                          color: selectedAttemptFilter == option.$1
                              ? this.context.tk.primary
                              : this.context.tk.textSecondary,
                          fontSize: 11.5,
                          fontWeight: selectedAttemptFilter == option.$1
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                        onSelected: (_) => setState(
                          () => selectedAttemptFilter = option.$1,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(child: Text('Available Tests',
                    style: TextStyle(color: navy, fontSize: 17,
                        fontWeight: FontWeight.bold))),
                  Text('${filteredTests.length} tests',
                    style: TextStyle(color: this.context.tk.textSecondary,
                      fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
                const SizedBox(height: 11),
                if (filteredTests.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Column(children: [
                      Icon(Icons.filter_alt_off_rounded,
                          color: this.context.tk.textMuted, size: 42),
                      const SizedBox(height: 10),
                      Text('इस फ़िल्टर में कोई Test नहीं मिला',
                        style: TextStyle(color: navy,
                            fontWeight: FontWeight.w700)),
                      const SizedBox(height: 5),
                      Text('दूसरा Type, Status या Search चुनकर देखें।',
                        style: TextStyle(color: this.context.tk.textSecondary,
                            fontSize: 12)),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            selectedTestType = 'all';
                            selectedAttemptFilter = 'all';
                            _searchQuery = '';
                          });
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('Clear Filters'),
                      ),
                    ]),
                  )
                else
                  ...filteredTests.map(_buildTestCard),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// ------------------------------------------------------------
/// REUSABLE UI COMPONENTS
/// ------------------------------------------------------------

class _ExamHeader extends StatelessWidget {
  final String examName;
  final String description;
  final IconData icon;

  const _ExamHeader({
    required this.examName,
    required this.description,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: [context.tk.primary, context.tk.primary],
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  examName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
class _SectionHeading extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionHeading({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

class _BrowseCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final int index;
  final VoidCallback onTap;

  const _BrowseCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.index,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: context.tk.primary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: context.tk.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  final String title;
  final String subtitle;

  const _EmptyView({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.menu_book_outlined,
              size: 54,
              color: context.tk.textMuted,
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 7),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.tk.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: context.tk.error),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: Icon(Icons.refresh),
              label: Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}