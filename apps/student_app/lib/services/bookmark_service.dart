import 'package:supabase_flutter/supabase_flutter.dart';

// Bookmark से संबंधित सभी Database Operations यहाँ होंगे।
class BookmarkService {
  final _supabase = Supabase.instance.client;

  // Logged-in Student की सभी Saved Question IDs प्राप्त करें।
  Future<Set<String>> getBookmarkedQuestionIds() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return {};

    final response = await _supabase
        .from('saved_questions')
        .select('question_id')
        .eq('user_id', user.id);

    return response.map<String>((item) => item['question_id'].toString()).toSet();
  }

  // Logged-in Student की चुनी हुई Question IDs में से Saved IDs प्राप्त करें।
  Future<Set<String>> getSavedQuestionIds(List<String> questionIds) async {
    final user = _supabase.auth.currentUser;
    if (user == null || questionIds.isEmpty) return {};

    final response = await _supabase
        .from('saved_questions')
        .select('question_id')
        .eq('user_id', user.id)
        .inFilter('question_id', questionIds);

    return response.map<String>((item) => item['question_id'].toString()).toSet();
  }

  // किसी एक Question को Bookmark में Save करें।
  Future<void> saveBookmark(String questionId) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('Please login first.');

    await _supabase.from('saved_questions').upsert(
      {'user_id': user.id, 'question_id': questionId},
      onConflict: 'user_id,question_id',
      ignoreDuplicates: true,
    );
  }

  // Question को Save या Unsave करें।
  Future<bool> toggleBookmark(String questionId, bool isCurrentlySaved) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('Please login first.');

    if (isCurrentlySaved) {
      await _supabase
          .from('saved_questions')
          .delete()
          .eq('user_id', user.id)
          .eq('question_id', questionId);
      return false;
    }

    await _supabase.from('saved_questions').upsert(
      {'user_id': user.id, 'question_id': questionId},
      onConflict: 'user_id,question_id',
      ignoreDuplicates: true,
    );
    return true;
  }

  // Student के Saved Questions, उनके Options और Subject/Topic नाम प्राप्त करें।
  Future<List<Map<String, dynamic>>> getSavedQuestions() async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('Please login first.');

    final savedResponse = await _supabase
        .from('saved_questions')
        .select('question_id, created_at')
        .eq('user_id', user.id)
        .order('created_at', ascending: false);

    final savedItems = savedResponse
        .map<Map<String, dynamic>>((item) => Map<String, dynamic>.from(item))
        .toList();

    if (savedItems.isEmpty) return [];

    final questionIds = savedItems
        .map((item) => item['question_id'].toString())
        .toList();

    // केवल Active Questions और उनके bilingual Options पढ़ें।
    final questionResponse = await _supabase
        .from('questions')
        .select(
          'id, question_text, question_text_hi, question_text_en, marks, '
          'subject_id, topic_id, question_origin, original_exam_name, original_exam_year, '
          'question_options(id, option_text, option_text_hi, option_text_en, sort_order)',
        )
        .inFilter('id', questionIds)
        .eq('is_active', true);

    final questions = questionResponse
        .map<Map<String, dynamic>>((item) => Map<String, dynamic>.from(item))
        .toList();

    final subjectIds = questions
        .map((item) => item['subject_id']?.toString())
        .whereType<String>()
        .toSet()
        .toList();
    final topicIds = questions
        .map((item) => item['topic_id']?.toString())
        .whereType<String>()
        .toSet()
        .toList();

    // Subject और Topic के नाम अलग Queries से लें; कोई अनुमानित Join नहीं।
    final Map<String, String> subjectNames = {};
    final Map<String, String> topicNames = {};

    if (subjectIds.isNotEmpty) {
      final rows = await _supabase
          .from('subjects')
          .select('id, name')
          .inFilter('id', subjectIds);
      for (final row in rows) {
        subjectNames[row['id'].toString()] = row['name']?.toString() ?? '';
      }
    }

    if (topicIds.isNotEmpty) {
      final rows = await _supabase
          .from('topics')
          .select('id, name')
          .inFilter('id', topicIds);
      for (final row in rows) {
        topicNames[row['id'].toString()] = row['name']?.toString() ?? '';
      }
    }

    // यदि RLS अनुमति दे तो उत्तर और व्याख्या भी सुरक्षित रूप से पढ़ें;
    // अन्यथा छात्र Secure RPC से विकल्प चुनकर उत्तर जाँच सकते हैं।
    final Map<String, String> correctOptionIds = {};
    final Map<String, Map<String, dynamic>> explanations = {};
    try {
      final answerRows = await _supabase
          .from('question_answers')
          .select('question_id, correct_option_id')
          .inFilter('question_id', questionIds);
      for (final row in answerRows) {
        final qid = row['question_id']?.toString();
        final cid = row['correct_option_id']?.toString();
        if (qid != null && cid != null && cid.isNotEmpty) {
          correctOptionIds[qid] = cid;
        }
      }
    } catch (_) {
      // RLS द्वारा प्रतिबंधित होने पर शांत Fallback
    }

    try {
      final explanationRows = await _supabase
          .from('question_explanations')
          .select(
            'question_id, explanation_text, explanation_text_hi, explanation_text_en',
          )
          .inFilter('question_id', questionIds);
      for (final row in explanationRows) {
        final qid = row['question_id']?.toString();
        if (qid != null) {
          explanations[qid] = Map<String, dynamic>.from(row);
        }
      }
    } catch (_) {
      // RLS द्वारा प्रतिबंधित होने पर शांत Fallback
    }

    // हर Question में Subject/Topic, Saved Date और optional Answer/Explanation जोड़ें।
    final questionMap = <String, Map<String, dynamic>>{};
    for (final question in questions) {
      final questionId = question['id'].toString();
      final options = List<Map<String, dynamic>>.from(
        question['question_options'] ?? [],
      )..sort((a, b) => ((a['sort_order'] as num?)?.toInt() ?? 0)
          .compareTo((b['sort_order'] as num?)?.toInt() ?? 0));
      final explanation = explanations[questionId];

      questionMap[questionId] = {
        ...question,
        'question_options': options,
        'subject_name': subjectNames[question['subject_id']?.toString()] ?? '',
        'topic_name': topicNames[question['topic_id']?.toString()] ?? '',
        'correct_option_id': correctOptionIds[questionId],
        'explanation_text': explanation?['explanation_text'],
        'explanation_text_hi': explanation?['explanation_text_hi'],
        'explanation_text_en': explanation?['explanation_text_en'],
      };
    }

    // Saved Questions का मूल क्रम (नवीनतम पहले) बनाए रखें।
    return savedItems
        .where((item) => questionMap.containsKey(item['question_id'].toString()))
        .map((item) => {
              ...questionMap[item['question_id'].toString()]!,
              'saved_at': item['created_at'],
            })
        .toList();
  }

  // Secure RPC से किसी Saved Question के चुने हुए उत्तर और व्याख्या की जाँच करें।
  Future<Map<String, dynamic>> checkSavedQuestionAnswer(
    String questionId,
    String selectedOptionId,
  ) async {
    final response = await _supabase.rpc(
      'record_student_revision_answer',
      params: {
        'p_question_id': questionId,
        'p_selected_option_id': selectedOptionId,
      },
    );
    return Map<String, dynamic>.from(response as Map);
  }

  // Saved Question को List से Remove करें।
  Future<void> removeBookmark(String questionId) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('Please login first.');

    await _supabase
        .from('saved_questions')
        .delete()
        .eq('user_id', user.id)
        .eq('question_id', questionId);
  }
}