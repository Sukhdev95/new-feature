part of '../exam_detail_screen.dart';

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
              setState(() { topicsFuture = next; });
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
