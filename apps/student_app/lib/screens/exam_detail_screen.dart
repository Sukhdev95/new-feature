import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'testkosh_theme.dart';

import '../services/language_service.dart';
import 'test_instructions_screen.dart';

part 'exam_detail/subject_catalog_screen.dart';
part 'exam_detail/topic_selection_screen.dart';
part 'exam_detail/topic_tests_screen.dart';
part 'exam_detail/exam_detail_widgets.dart';


/// TestKosh: Subject-first catalogue
/// समान नाम वाले Subjects को एक ही कार्ड में दिखाएँ, पुराने Exam records सुरक्षित रखें।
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
