import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'testkosh_theme.dart';
import '../utils/test_attempt_timing.dart';

import 'result_screen.dart';
import '../services/bookmark_service.dart';
import 'dart:convert';
import '../widgets/report_question_sheet.dart';
// चुनी हुई Hindi या English भाषा प्राप्त करने की Service


// Test Screen - Database से Questions और Options दिखाने के लिए
class TestScreen extends StatefulWidget {
  final String testId;
  final String testTitle;
  final int durationMinutes;
  final int totalMarks;
  final String? resumeAttemptId;
  final Map<String, String>? initialAnswers;
  final Set<String>? initialReviewIds;
  final int? initialRemainingSeconds;

  const TestScreen({
    super.key,
    required this.testId,
    required this.testTitle,
    required this.durationMinutes,
    required this.totalMarks,
    this.resumeAttemptId,
    this.initialAnswers,
    this.initialReviewIds,
    this.initialRemainingSeconds,
  });

  @override
  State<TestScreen> createState() => _TestScreenState();
}

class _TestScreenState extends State<TestScreen> with WidgetsBindingObserver {
  // Database से Questions लाने वाला Future
  late Future<List<Map<String, dynamic>>> questionsFuture;

  // Test Q&A की भाषा App Language से स्वतंत्र रहेगी; शुरुआत हमेशा Hindi से होगी।
  bool _isQuestionHindi = true;
  double _questionFontScale = 1.0;
  String _paletteFilter = 'all';
  static const List<double> _fontScales = [0.9, 1.0, 1.15, 1.3];
  OverlayEntry? _questionLanguageHintEntry;
  final LayerLink _questionLanguageIconLink = LayerLink();

  // वर्तमान Question का Index
  int currentIndex = 0;

  // विद्यार्थी द्वारा चुने गए Answers
  // Key = Question ID, Value = Selected Option ID
  final Map<String, String> selectedAnswers = {};
  // बाद में हल करने के लिए Mark किए गए Questions
  final Set<String> markedForReview = {};
  // जिन Questions का latest answer अभी server पर confirm नहीं हुआ।
  final Set<String> _dirtyQuestionIds = {};

  // Bookmark Service और Saved Questions की IDs
  final BookmarkService _bookmarkService = BookmarkService();
  final Set<String> bookmarkedQuestionIds = {};

  // Timer में बचा हुआ समय (Seconds में)
  late int remainingSeconds;

  // Countdown Timer का Reference
  Timer? testTimer;

  // समय समाप्त होने का Message एक ही बार दिखाने के लिए
  bool timeUpDialogShown = false;

  // 5 मिनट की Warning केवल एक बार दिखाने के लिए
  bool timeWarningShown = false;

  // एक Test को दो बार Submit होने से रोकें
  bool isSubmitting = false;

  // Database में चल रहे Attempt की ID
  String? currentAttemptId;

  // उसी Attempt की स्थायी Idempotency Key
  String? currentIdempotencyKey;

  // Attempt शुरू होने की स्थिति
  bool isAttemptReady = false;

  // Attempt Initialization में Error
  String? attemptInitializationError;

  // Auto-Save Requests को क्रम से चलाने के लिए
  Future<void> saveQueue = Future.value();

  // Attempt शुरू होने से Submit तक वास्तविक समय मापें।
  final Stopwatch _testStopwatch = Stopwatch();
  DateTime? _attemptStartedAt;

  // Screen शुरू होने पर ये काम होंगे
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Questions Database से Load करें
    questionsFuture = loadQuestions();

    // हर नई Entry पर पूरा Timer मिलेगा
    remainingSeconds = widget.durationMinutes * 60;

    // नया Attempt शुरू करें
    if (widget.resumeAttemptId != null && widget.resumeAttemptId!.isNotEmpty) {
      currentAttemptId = widget.resumeAttemptId;
      currentIdempotencyKey = widget.resumeAttemptId;
      if (widget.initialAnswers != null) selectedAnswers.addAll(widget.initialAnswers!);
      if (widget.initialReviewIds != null) markedForReview.addAll(widget.initialReviewIds!);
      if (widget.initialRemainingSeconds != null && widget.initialRemainingSeconds! > 0) {
        remainingSeconds = widget.initialRemainingSeconds!;
      }
      isAttemptReady = true;
      _attemptStartedAt = DateTime.now();
      _testStopwatch..reset()..start();
      startTimer();
    } else {
      initializeTestAttempt();
    }
    _loadFontScale();

    // स्क्रीन खुलते ही Translate आइकन के ठीक नीचे Info Bubble दिखाएँ।
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showQuestionLanguageHint();
    });
  }

  Future<void> _loadFontScale() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getDouble('testkosh_question_font_scale');
      if (saved != null && _fontScales.contains(saved) && mounted) {
        setState(() => _questionFontScale = saved);
      }
    } catch (_) {
      // Default font scale (1.0) remains active if SharedPreferences fails.
    }
  }

  Future<void> _cycleFontScale() async {
    final currentPos = _fontScales.indexOf(_questionFontScale);
    final nextScale = _fontScales[(currentPos + 1) % _fontScales.length];
    setState(() => _questionFontScale = nextScale);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('testkosh_question_font_scale', nextScale);
    } catch (_) {}

    if (!mounted) return;
    final pct = (nextScale * 100).round();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 1100),
          content: Text('Text Size: $pct%'),
        ),
      );
  }

  // हर बार Test खोलने पर नया Attempt शुरू करें
  Future<void> initializeTestAttempt() async {
    if (mounted && attemptInitializationError != null) {
      setState(() {
        attemptInitializationError = null;
      });
    }
    try {
      final supabase = Supabase.instance.client;
      final currentUser = supabase.auth.currentUser;

      if (currentUser == null) {
        throw Exception('कृपया पहले Login करें।');
      }

      // इसी Screen Session में Retry होने पर वही Key इस्तेमाल होगी।
      // App दोबारा खुलने पर नया State बनेगा और नई Key बनेगी।
      final idempotencyKey =
          currentIdempotencyKey ?? const Uuid().v4();

      currentIdempotencyKey = idempotencyKey;

      // नई Attempt Key Local Storage में सुरक्षित करें
      final prefs = await SharedPreferences.getInstance();
      final storageKey =
          'testkosh_submission_${currentUser.id}_${widget.testId}';

      await prefs.setString(storageKey, idempotencyKey);

      if (!mounted) return;

      dynamic saved;
      try {
        saved = await supabase.rpc('get_resumable_test_attempt');
      } catch (error) {
        debugPrint('RESUME ERROR: $error');
      }
      if (!mounted) return;
      if (saved != null && saved['test_id'].toString() == widget.testId) {
        currentAttemptId = saved['attempt_id'].toString();
        currentIdempotencyKey = currentAttemptId;
        selectedAnswers.addAll(Map<String, String>.from(saved['saved_answers']));
        markedForReview.addAll(List<String>.from(saved['review_ids']));
        remainingSeconds = (saved['remaining_seconds'] as num).toInt();
        _attemptStartedAt = DateTime.now().subtract(Duration(
            seconds: widget.durationMinutes * 60 - remainingSeconds));
        _testStopwatch..reset()..start();
        await _restoreDraft();
        if (!mounted) return;
        setState(() => isAttemptReady = true);
        startTimer();
        return;
      }

      // पुराने अधूरे Attempt को Cancel करके नया Attempt बनाएँ
      final response = await supabase.rpc(
        'start_fresh_test_attempt',
        params: {
          'p_test_id': widget.testId,
          'p_idempotency_key': idempotencyKey,
        },
      );

      final rows = List<Map<String, dynamic>>.from(response);

      if (rows.isEmpty) {
        throw Exception('नया Attempt प्राप्त नहीं हुआ।');
      }

      final attempt = rows.first;

      currentAttemptId = attempt['attempt_id'].toString();
      currentIdempotencyKey =
          attempt['idempotency_key'].toString();

      // हर नया Attempt बिल्कुल शुरुआत से होगा
      currentIndex = 0;
      selectedAnswers.clear();
      markedForReview.clear();
      saveQueue = Future.value();

      remainingSeconds = widget.durationMinutes * 60;
      timeUpDialogShown = false;
      timeWarningShown = false;

      if (!mounted) return;

      setState(() {
        isAttemptReady = true;
        attemptInitializationError = null;
      });

      debugPrint('FRESH ATTEMPT STARTED');
      debugPrint('ATTEMPT ID: $currentAttemptId');
      debugPrint('RESTORED ANSWERS: 0');
      debugPrint('TIMER: RESET');

      // Attempt तैयार होने के बाद वास्तविक समय मापना शुरू करें।
      _attemptStartedAt = DateTime.now();
      _testStopwatch
        ..reset()
        ..start();

      // पूरा Timer शुरू करें
      startTimer();
    } catch (error, stackTrace) {
      debugPrint('FRESH ATTEMPT ERROR: $error');
      debugPrint('$stackTrace');

      if (!mounted) return;

      setState(() {
        isAttemptReady = false;
        attemptInitializationError =
            'टेस्ट शुरू नहीं हो सका। कृपया Internet Connection जाँचकर पुनः प्रयास करें।';
      });
    }
  }

  bool _isFlushing = false;
  String get _draftKey => 'testkosh_draft_$currentAttemptId';

  // जो Answers अभी Server पर नहीं पहुँचे, उन्हें Phone में रखें
  Future<void> _storeDraft() async {
    final draft = {
      for (final id in _dirtyQuestionIds)
        id: [selectedAnswers[id], markedForReview.contains(id)],
    };
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_draftKey, jsonEncode(draft));
  }

  Future<void> _restoreDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_draftKey);
    if (raw == null) return;
    (jsonDecode(raw) as Map<String, dynamic>).forEach((id, value) {
      final option = value[0] as String?;
      option == null ? selectedAnswers.remove(id) : selectedAnswers[id] = option;
      value[1] == true ? markedForReview.add(id) : markedForReview.remove(id);
      _dirtyQuestionIds.add(id);
    });
  }

  // Answer और Review Status को Supabase में Auto-Save करें
  Future<void> _queueAnswerSave(String questionId) {
    final attemptId = currentAttemptId;
    _dirtyQuestionIds.add(questionId);
    if (attemptId != null) _storeDraft();

    if (attemptId == null) {
      return Future.error(
        Exception('Test Attempt अभी तैयार नहीं है।'),
      );
    }

    // पहले से चल रहे Save के पूरा होने के बाद अगला Save करें
    final nextSave = saveQueue.catchError((error) {
      // पिछला Save असफल होने पर भी अगला Save चलने दें
      debugPrint('PREVIOUS AUTO-SAVE ERROR: $error');
    }).then((_) async {
      // Save के समय नवीनतम Answer और Review Status लें
      final selectedOptionId = selectedAnswers[questionId];
      final isMarked = markedForReview.contains(questionId);

      await Supabase.instance.client.rpc(
        'save_test_attempt_answer',
        params: {
          'p_attempt_id': attemptId,
          'p_question_id': questionId,
          'p_selected_option_id': selectedOptionId,
          'p_is_marked_for_review': isMarked,
        },
      );

      _dirtyQuestionIds.remove(questionId);
      await _storeDraft();
      debugPrint('AUTO-SAVED QUESTION: $questionId');
    });

    saveQueue = nextSave;

    return nextSave;
  }

  // नई multi-image metadata और पुराने single image URL दोनों को support करें।
  List<String> _questionImageUrls(Map<String, dynamic> question) {
    final urls = <String>[];
    final media = question['question_media'];
    if (media is List) {
      for (final item in media) {
        if (item is Map && item['url'] is String) {
          final url = (item['url'] as String).trim();
          if (url.isNotEmpty && !urls.contains(url)) urls.add(url);
        }
      }
    }
    final legacy = question['question_image_url']?.toString().trim() ?? '';
    if (urls.isEmpty && legacy.isNotEmpty) urls.add(legacy);
    return urls.take(5).toList();
  }

  // Supabase से Questions और उनके Options प्राप्त करें
  Future<List<Map<String, dynamic>>> loadQuestions() async {
    final supabase = Supabase.instance.client;

    // Test के Question IDs नई Mapping Table से प्राप्त करें
        // Test के Question IDs और Test-specific sort_order नई Mapping Table से प्राप्त करें
    final mappingResponse = await supabase
        .from('test_questions')
        .select('question_id, marks, negative_marks, sort_order')
        .eq('test_id', widget.testId)
        .order('sort_order', ascending: true);

    if (mappingResponse.isEmpty) {
      return [];
    }

    final questionIds = mappingResponse
        .map((mapping) => mapping['question_id'] as String)
        .toList();

    // Mapping में मिले IDs के Questions, Image URL और bilingual content लाएँ
    final questionResponse = await supabase
        .from('questions')
        .select(
          'id, question_text, question_text_hi, question_text_en, '
          'question_image_url, question_media, question_origin, original_exam_name, '
          'original_exam_year, marks, negative_marks, sort_order',
        )
        .inFilter('id', questionIds)
        .eq('is_active', true);

    final questionsById = {
      for (final q in questionResponse)
        q['id'] as String: Map<String, dynamic>.from(q),
    };

    // test_questions के sort_order के क्रम में ही Questions सजाएँ
    final List<Map<String, dynamic>> questions = [];
    for (final mapping in mappingResponse) {
      final qId = mapping['question_id'] as String;
      final question = questionsById[qId];
      if (question == null) continue;
      question['marks'] = mapping['marks'] ?? question['marks'];
      question['negative_marks'] =
          mapping['negative_marks'] ?? question['negative_marks'];
      questions.add(question);
    }

    if (questions.isEmpty) {
      return [];
    }

    final loadedQuestionIds = questions
        .map((question) => question['id'] as String)
        .toList();

    // पहले से Bookmark किए गए Questions की IDs प्राप्त करें
    // Bookmark Query Fail होने पर भी Test के Questions लोड होते रहेंगे
    try {
      final savedIds = await _bookmarkService.getSavedQuestionIds(questionIds);

      bookmarkedQuestionIds.clear();
      bookmarkedQuestionIds.addAll(savedIds);
    } catch (error) {
      // Bookmark में Error आने पर उसे Terminal में दिखाएँ
      debugPrint('Bookmark Load Error: $error');

      // Test के Questions लोड होने से नहीं रुकेंगे
      bookmarkedQuestionIds.clear();
    }

    // अब इन Questions के Options प्राप्त करें
    final optionResponse = await supabase
        .from('question_options')
        .select(
          'id, question_id, option_text, option_text_hi, option_text_en, '
          'sort_order',
        )
        .inFilter('question_id', loadedQuestionIds)
        .order('sort_order', ascending: true);

    final options = optionResponse
        .map<Map<String, dynamic>>(
          (option) => Map<String, dynamic>.from(option),
        )
        .toList();

    // प्रत्येक Question के साथ उसके Options जोड़ें
    for (final question in questions) {
      question['options'] = options
          .where((option) => option['question_id'] == question['id'])
          .toList();
    }

    return questions;
  }

  // Test में 5 मिनट शेष होने पर Warning दिखाएँ
  void showTimeWarning() {
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Time Warning!', style: TextStyle(color: context.tk.error)),
        content: Text(
          'आपके Test में केवल 5 मिनट शेष हैं। '
          'कृपया अपने बाकी Questions पूरे करें।',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },
            child: Text('Continue Test'),
          ),
        ],
      ),
    );
  }

  // Countdown Timer शुरू करना
  void startTimer() {
    testTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      // Screen बंद हो चुकी है तो Timer रोक दें
      if (!mounted) {
        timer.cancel();
        return;
      }

      // हर 15 Second में अटके हुए Answers दोबारा भेजें
      if (timer.tick % 15 == 0 && _dirtyQuestionIds.isNotEmpty && !_isFlushing) {
        _isFlushing = true;
        _flushPendingAttemptSaves().whenComplete(() => _isFlushing = false);
      }

      if (remainingSeconds > 0) {
        setState(() {
          remainingSeconds--;
        });

        // ठीक 5 मिनट शेष होने पर एक बार Warning दिखाएँ
        if (remainingSeconds == 300 && !timeWarningShown) {
          timeWarningShown = true;
          showTimeWarning();
        }
      } else {
        // समय समाप्त होने पर Timer बंद करें
        timer.cancel();

        if (!timeUpDialogShown) {
          timeUpDialogShown = true;

          // विद्यार्थी को समय समाप्त होने की सूचना दें
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('समय समाप्त! आपका Test Submit हो रहा है।'),
            ),
          );

          // बिना Confirmation के Test अपने आप Submit करें
          if (mounted && !isSubmitting) {
            submitTest([]);
          }
        }
      }
    });
  }

  // Seconds को HH:MM:SS में बदलना
  String formatTime(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remaining = seconds % 60;

    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${remaining.toString().padLeft(2, '0')}';
  }

  // App background होने पर pending Auto-Save को पूरा होने का अवसर दें।
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _flushPendingAttemptSaves();
    } else if (state == AppLifecycleState.resumed &&
        isAttemptReady &&
        !isSubmitting &&
        _attemptStartedAt != null) {
      // बैकग्राउंड में बीता हुआ वास्तविक समय घटाकर Timer को तुरंत Sync करें
      final elapsed = DateTime.now().difference(_attemptStartedAt!).inSeconds;
      final totalDuration = widget.durationMinutes * 60;
      final updatedRemaining = (totalDuration - elapsed).clamp(0, totalDuration);

      if (mounted) {
        setState(() => remainingSeconds = updatedRemaining);
      }

      if (updatedRemaining == 0 && !timeUpDialogShown) {
        testTimer?.cancel();
        timeUpDialogShown = true;
        if (mounted && !isSubmitting) {
          submitTest([]);
        }
      }
    }
  }

  Future<void> _flushPendingAttemptSaves() async {
    try {
      await saveQueue;
    } catch (error) {
      debugPrint('BACKGROUND AUTO-SAVE ERROR: $error');
    }

    // Failed RPC को background transition पर एक बार फिर भेजें।
    final pendingQuestionIds = _dirtyQuestionIds.toList();
    for (final questionId in pendingQuestionIds) {
      try {
        await _queueAnswerSave(questionId);
      } catch (error) {
        debugPrint('BACKGROUND AUTO-SAVE RETRY FAILED: $error');
      }
    }
  }

  // Screen बंद होने पर Timer रोकना
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    testTimer?.cancel();
    _questionLanguageHintEntry?.remove();
    _questionLanguageHintEntry = null;
    super.dispose();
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

  // चुनी हुई भाषा का Text लें; खाली होने पर दूसरी भाषा का उपयोग करें।
  String getLocalizedText(
    Map<String, dynamic> data, {
    required String hindiKey,
    required String englishKey,
    required String fallbackKey,
    required bool isHindi,
  }) {
    final preferredText = data[isHindi ? hindiKey : englishKey];
    final alternateText = data[isHindi ? englishKey : hindiKey];
    final oldText = data[fallbackKey];

    if (preferredText != null && preferredText.toString().trim().isNotEmpty) {
      return preferredText.toString();
    }

    if (alternateText != null && alternateText.toString().trim().isNotEmpty) {
      return alternateText.toString();
    }

    return oldText?.toString() ?? '';
  }

  // अगला Question
  void nextQuestion(int totalQuestions) {
    if (currentIndex < totalQuestions - 1) {
      setState(() {
        currentIndex++;
      });
    }
  }

  // पिछला Question
  void previousQuestion() {
    if (currentIndex > 0) {
      setState(() {
        currentIndex--;
      });
    }
  }

  // किसी भी Question Number पर सीधे जाने के लिए
  void goToQuestion(int index) {
    setState(() {
      currentIndex = index;
    });
  }

  // बिना सक्रिय Attempt या Error स्थिति में सीधे पिछली Screen पर लौटें।
  void _exitScreenDirectly() {
    testTimer?.cancel();
    _questionLanguageHintEntry?.remove();
    _questionLanguageHintEntry = null;
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _clearLocalSubmissionKey() async {
    try {
      final currentUser = Supabase.instance.client.auth.currentUser;
      if (currentUser == null) return;
      final prefs = await SharedPreferences.getInstance();
      final storageKey =
          'testkosh_submission_${currentUser.id}_${widget.testId}';
      if (prefs.getString(storageKey) == currentIdempotencyKey) {
        await prefs.remove(storageKey);
      }
    } catch (error) {
      debugPrint('CLEAR LOCAL KEY ERROR: $error');
    }
  }

  // Test से बाहर जाने से पहले Confirmation दिखाएँ
  void showExitConfirmation() {
    if (isSubmitting) return;

    // यदि Attempt अभी शुरू नहीं हुआ है (जैसे Offline/Error/Loading), तो सीधे Back जाने दें।
    if (!isAttemptReady || currentAttemptId == null) {
      _exitScreenDirectly();
      return;
    }

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Exit Test?'),
        content: Text(
          'क्या आप Test से बाहर जाना चाहते हैं? '
          'बाहर जाने पर यह Attempt Cancel हो जाएगा और अगली बार Test शुरुआत से शुरू होगा।',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },
            child: Text('Continue Test'),
          ),
          TextButton(
            onPressed: () async {
              // Dialog बंद करें
              Navigator.pop(dialogContext);

              // Timer तुरंत रोकें
              testTimer?.cancel();

              // Database में Attempt Cancel करें (Offline होने पर भी User को फँसने न दें)
              try {
                try {
                  await saveQueue.timeout(const Duration(seconds: 3));
                } catch (saveError) {
                  debugPrint('EXIT AUTO-SAVE ERROR: $saveError');
                }

                final attemptId = currentAttemptId;
                if (attemptId != null) {
                  await Supabase.instance.client.rpc(
                    'cancel_test_attempt',
                    params: {
                      'p_attempt_id': attemptId,
                    },
                  ).timeout(const Duration(seconds: 6));
                }

                await _clearLocalSubmissionKey();

                if (!mounted) return;
                _exitScreenDirectly();
              } catch (error) {
                debugPrint('ATTEMPT CANCEL ERROR: $error');
                await _clearLocalSubmissionKey();

                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'नेटवर्क न होने के कारण आप सीधे Test से बाहर आ गए हैं।',
                    ),
                  ),
                );
                _exitScreenDirectly();
              }
            },
            child: Text(
              'Exit Test',
              style: TextStyle(color: context.tk.error),
            ),
          ),
        ],
      ),
    );
  }

  // Submit Button दबाने पर Confirmation Dialog दिखाएँ
  Future<void> showSubmitConfirmation(
    List<Map<String, dynamic>> questions,
  ) async {
    // Submission चल रहा है तो नया Dialog न खोलें
    if (isSubmitting) return;
    // Attempted और Unanswered Questions की गिनती
    final attemptedCount = selectedAnswers.length;
    final unansweredCount = questions.length - attemptedCount;
    // Review के लिए Mark किए गए Questions की गिनती
    final reviewCount = markedForReview.length;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Submit Test?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total Questions: ${questions.length}\n'
                'Attempted: $attemptedCount\n'
                'Unanswered: $unansweredCount\n'
                'Marked for Review: $reviewCount',
              ),

              // सभी Questions हल नहीं होने पर Warning
              if (unansweredCount > 0) ...[
                const SizedBox(height: 12),
                Text(
                  '⚠️ कुछ Questions अभी भी Unanswered हैं। '
                  'क्या आप फिर भी Test Submit करना चाहते हैं?',
                  style: TextStyle(
                    color: context.tk.error,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ] else ...[
                const SizedBox(height: 12),
                Text(
                  'क्या आप Test Submit करना चाहते हैं?',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: Text('Submit'),
            ),
          ],
        );
      },
    );

    if (confirm == true && mounted) {
      await submitTest(questions);
    }
  }

  // Current Question को Bookmark या Unbookmark करें
  Future<void> toggleQuestionBookmark(String questionId) async {
    final isCurrentlySaved = bookmarkedQuestionIds.contains(questionId);

    try {
      final isSaved = await _bookmarkService.toggleBookmark(
        questionId,
        isCurrentlySaved,
      );

      if (!mounted) return;

      setState(() {
        if (isSaved) {
          bookmarkedQuestionIds.add(questionId);
        } else {
          bookmarkedQuestionIds.remove(questionId);
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isSaved
                ? 'Question Saved Successfully!'
                : 'Question Removed from Saved List.',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Bookmark Error: $error')));
    }
  }

  // Answers को Supabase Server पर Submit करें
  Future<void> submitTest(List<Map<String, dynamic>> questions) async {
    // पहले से Submission चल रहा है तो दोबारा Submit न करें
    if (isSubmitting) return;

    // Submit पर समय freeze करें; RPC/network wait को test time में न जोड़ें।
    final timeTakenSeconds = TestAttemptTiming.calculateSeconds(
      stopwatchSeconds: _testStopwatch.elapsed.inSeconds,
      wallClockSeconds: _attemptStartedAt == null
          ? 0
          : DateTime.now().difference(_attemptStartedAt!).inSeconds,
      countdownSeconds: widget.durationMinutes * 60 - remainingSeconds,
      durationSeconds: widget.durationMinutes * 60,
    );
    _testStopwatch.stop();
    debugPrint('TEST TIME TAKEN (seconds): $timeTakenSeconds');

    setState(() {
      isSubmitting = true;
      
    });

    // Submit से पहले सभी Pending Auto-Save पूरे होने दें
    try {
      await saveQueue;
    } catch (error) {
      // Auto-Save असफल होने पर भी Final Submission में
      // सभी Answers दोबारा भेजे जाएँगे
      debugPrint('PENDING AUTO-SAVE ERROR: $error');
    }

    try {
      // Logged-in Student की ID प्राप्त करें
      final currentUser = Supabase.instance.client.auth.currentUser;

      if (currentUser == null) {
        throw Exception('कृपया पहले Login करें।');
      }

      // Timer से Automatic Submission पर Questions List खाली आ सकती है
      final List<Map<String, dynamic>> submissionQuestions =
          questions.isNotEmpty ? questions : await questionsFuture;

      if (submissionQuestions.isEmpty) {
        throw Exception('Test में कोई Question उपलब्ध नहीं है।');
      }

      // इसी Active Attempt की Idempotency Key इस्तेमाल करें
      final idempotencyKey = currentIdempotencyKey;

      if (idempotencyKey == null || currentAttemptId == null) {
        throw Exception('Active Test Attempt उपलब्ध नहीं है।');
      }

      // Retry में भी यही Key रहेगी
      final prefs = await SharedPreferences.getInstance();

      final storageKey =
          'testkosh_submission_${currentUser.id}_${widget.testId}';

      await prefs.setString(storageKey, idempotencyKey);

      // सभी Questions के Answers तैयार करें
      final answers = submissionQuestions.map((question) {
        final questionId = question['id'] as String;

        return <String, dynamic>{
          'question_id': questionId,
          'selected_option_id': selectedAnswers[questionId],
        };
      }).toList();

      // पहले से बने in_progress Attempt को ही Finalize करें।
      // पुराने submit_test_attempt में same Idempotency Key मिलने पर
      // function पुराना Attempt ID लौटा देता था और समय update नहीं करता था।
      final attemptId = await Supabase.instance.client.rpc(
        'finalize_test_attempt',
        params: {
          'p_attempt_id': currentAttemptId,
          'p_test_id': widget.testId,
          'p_answers': answers,
          'p_time_taken_seconds': timeTakenSeconds,
        },
      );

      // Main Submission सफल है।
      // Review Marks की समस्या से Attempt दोबारा Submit नहीं होगा।
      try {
        await Supabase.instance.client.rpc(
          'save_attempt_review_marks',
          params: {
            'p_attempt_id': attemptId.toString(),
            'p_question_ids': markedForReview.toList(),
          },
        );
      } catch (reviewError) {
        debugPrint('Review Marks Save Error: $reviewError');
      }

      if (!mounted) return;

      // Submission सफल होने के बाद Pending Key हटाएँ।
      // इससे अगली बार Test देने पर नई Key Generate होगी।
      try {
        await prefs.remove(storageKey);
      } catch (storageError) {
        // Key Clear न हो पाने पर भी सफल Attempt को दोबारा Submit न मानें।
        debugPrint('Submission Key Clear Error: $storageError');
      }

      if (!mounted) return;

      // Timer बंद करें
      testTimer?.cancel();

      // Result Screen खोलें
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => ResultScreen(
            attemptId: attemptId.toString(),
            testTitle: widget.testTitle,
          ),
        ),
      );
    } catch (error) {
      // केवल Main Submission Fail होने पर Retry की अनुमति दें।
      // Saved Idempotency Key को Clear नहीं करेंगे।
      if (mounted) {
        if (!_testStopwatch.isRunning) {
          _testStopwatch.start();
        }
        setState(() {
          isSubmitting = false;
        });

        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Submission Error: $error')));
      }
    }
  }

  // सभी Questions का Status Summary compact style में दिखाएँ।
  Widget buildQuestionSummary(List<Map<String, dynamic>> questions) {
    final answeredCount = selectedAnswers.length;
    final unansweredCount = questions.length - answeredCount;
    final reviewCount = markedForReview.length;

    Widget statusItem(String label, int count, Color color, IconData icon) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Text('$label $count', style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
        ],
      );
    }

    final isSyncing = _dirtyQuestionIds.isNotEmpty;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.tk.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.tk.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 10,
              runSpacing: 6,
              children: [
                statusItem('Answered', answeredCount, context.tk.success, Icons.check_circle),
                statusItem('Unanswered', unansweredCount, context.tk.textSecondary, Icons.circle_outlined),
                statusItem('Review', reviewCount, context.tk.warning, Icons.bookmark),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isSyncing ? Icons.sync_rounded : Icons.cloud_done_outlined,
                      size: 14,
                      color: isSyncing ? context.tk.accent : context.tk.success,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isSyncing ? 'Saving...' : 'Saved',
                      style: TextStyle(
                        color: isSyncing ? context.tk.accent : context.tk.textSecondary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: () => _openFullQuestionGrid(questions),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: context.tk.primarySoft,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.apps_rounded, size: 15, color: context.tk.primary),
                  const SizedBox(width: 4),
                  Text(
                    'Grid',
                    style: TextStyle(
                      color: context.tk.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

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
        onSelected: (_) => setState(() => _paletteFilter = value),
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
            Wrap(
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
  // यदि वह खाली है तो दूसरी भाषा और फिर पुराने Text का उपयोग करें।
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

  @override
  Widget build(BuildContext context) {
    // वर्तमान में चुनी हुई App Language प्राप्त करें
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || isSubmitting) return;

        showExitConfirmation();
      },
      child: Scaffold(
        appBar: AppBar(
          actions: [
            IconButton(
              tooltip: 'Text Size (${(_questionFontScale * 100).round()}%)',
              icon: const Icon(Icons.format_size_rounded),
              onPressed: _cycleFontScale,
            ),
            // यह Icon केवल Question और Answer Options की भाषा बदलेगा।
            CompositedTransformTarget(
              link: _questionLanguageIconLink,
              child: IconButton(
              tooltip: _isQuestionHindi ? 'View Q&A in English' : 'प्रश्न हिन्दी में देखें',
              icon: Icon(Icons.translate_rounded),
              onPressed: () {
                setState(() => _isQuestionHindi = !_isQuestionHindi);
              },
            ),
            ),
          ],
          title: Text(widget.testTitle, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w700)),
          backgroundColor: this.context.tk.primary,
          foregroundColor: this.context.tk.onPrimary,
          elevation: 0,
        ),

        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: questionsFuture,
          builder: (context, snapshot) {
          // पहले Database Attempt तैयार होने की जाँच करें
          if (!isAttemptReady) {
            return Center(
              child: attemptInitializationError == null
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.cloud_off_rounded,
                            size: 48,
                            color: this.context.tk.textMuted,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Test शुरू नहीं हो सका।',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: this.context.tk.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            attemptInitializationError!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: this.context.tk.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            alignment: WrapAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _exitScreenDirectly,
                                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                                label: const Text('वापस जाएँ'),
                              ),
                              ElevatedButton.icon(
                                onPressed: () {
                                  setState(() {
                                    questionsFuture = loadQuestions();
                                  });
                                  initializeTestAttempt();
                                },
                                icon: const Icon(Icons.refresh_rounded, size: 18),
                                label: const Text('Retry'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
            );
          }

          // इसके बाद Questions Load होने की जाँच करें
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }
            // Error स्थिति
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 48,
                        color: this.context.tk.textMuted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Questions लोड नहीं हो सके।',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: this.context.tk.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'कृपया Internet Connection जाँचकर दोबारा प्रयास करें।',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: this.context.tk.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _exitScreenDirectly,
                            icon: const Icon(Icons.arrow_back_rounded, size: 18),
                            label: const Text('वापस जाएँ'),
                          ),
                          ElevatedButton.icon(
                            onPressed: () {
                              setState(() {
                                questionsFuture = loadQuestions();
                              });
                            },
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }

            final questions = snapshot.data ?? [];

            // कोई Question उपलब्ध नहीं है
            if (questions.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.quiz_outlined,
                        size: 48,
                        color: this.context.tk.textMuted,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'इस Test में अभी कोई Question उपलब्ध नहीं है।',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: _exitScreenDirectly,
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('वापस जाएँ'),
                      ),
                    ],
                  ),
                ),
              );
            }

            // Current Question प्राप्त करें
            final question = questions[currentIndex];

            final questionId = question['id'] as String;
            final options = question['options'] as List<Map<String, dynamic>>;

            // वर्तमान Question का Review Status
            final isMarkedForReview = markedForReview.contains(questionId);
            final selectedOptionId = selectedAnswers[questionId];

            return Column(
              children: [
                // Live Test का मुख्य Header: Question Progress और Timer
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: Theme.of(context).brightness == Brightness.dark
                          ? [this.context.tk.surfaceSoft, this.context.tk.surface]
                          : [this.context.tk.primary, this.context.tk.primary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Question ${currentIndex + 1} of ${questions.length}',
                              style: TextStyle(color: this.context.tk.onHeader, fontSize: 17, fontWeight: FontWeight.w800),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: remainingSeconds <= 300 ? this.context.tk.errorSoft : Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.timer_rounded, size: 17,
                                  color: remainingSeconds <= 300 ? this.context.tk.error : this.context.tk.onHeader),
                                const SizedBox(width: 6),
                                Text(
                                  formatTime(remainingSeconds),
                                  style: TextStyle(
                                    color: remainingSeconds <= 300 ? this.context.tk.error : this.context.tk.onHeader,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: Text('Total Marks: ${widget.totalMarks}',
                            style: TextStyle(color: this.context.tk.onHeader.withValues(alpha: 0.78), fontSize: 12))),
                          Text('Answered: ${selectedAnswers.length}/${questions.length}',
                            style: TextStyle(color: this.context.tk.onHeader, fontSize: 12, fontWeight: FontWeight.w700)),
                        ],
                      ),
                      const SizedBox(height: 9),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: LinearProgressIndicator(
                          value: (currentIndex + 1) / questions.length,
                          minHeight: 7,
                          color: this.context.tk.accent,
                          backgroundColor: this.context.tk.border,
                        ),
                      ),
                    ],
                  ),
                ),

                // Questions का Status Summary दिखाएँ
                buildQuestionSummary(questions),
                // सभी Questions का Navigation Panel दिखाएँ
                buildQuestionPalette(questions),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          // चुनी हुई भाषा में Question Text दिखाएँ
                          'Q${currentIndex + 1}. ${_getLocalizedText(question, isHindi: _isQuestionHindi, hindiKey: 'question_text_hi', englishKey: 'question_text_en', fallbackKey: 'question_text')}',
                          style: TextStyle(
                            fontSize: 19 * _questionFontScale,
                            height: 1.4,
                            fontWeight: FontWeight.bold,
                            color: this.context.tk.primary,
                          ),
                        ),

                        ..._questionImageUrls(question).map((imageUrl) => Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Image.network(
                              imageUrl,
                              width: double.infinity,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const SizedBox.shrink(),
                            ),
                          ),
                        )),

                        // Mixed PYQ Test में हर प्रश्न का अपना Exam / Year दिखाएँ।
                        if ((question['question_origin']?.toString() == 'pyq') &&
                            ((question['original_exam_name']?.toString() ?? '').trim().isNotEmpty || question['original_exam_year'] != null)) ...[
                          const SizedBox(height: 9),
                          Text(
                            [
                              if ((question['original_exam_name']?.toString() ?? '').trim().isNotEmpty) question['original_exam_name'].toString(),
                              if (question['original_exam_year'] != null) question['original_exam_year'].toString(),
                            ].join(' • '),
                            style: TextStyle(
                              color: this.context.tk.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],

                        const SizedBox(height: 22),
                        // Mark, Bookmark और Reset Buttons को एक लाइन में दिखाएँ
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Bookmark Button
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                minimumSize: const Size(0, 32),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                toggleQuestionBookmark(questionId);
                              },
                              icon: Icon(
                                bookmarkedQuestionIds.contains(questionId)
                                    ? Icons.bookmark
                                    : Icons.bookmark_border,
                                color: this.context.tk.accent,
                                size: 18,
                              ),
                              label: Text(
                                bookmarkedQuestionIds.contains(questionId)
                                    ? 'Saved'
                                    : 'Save',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),

                            // Mark for Review Button
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                minimumSize: const Size(0, 32),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                if (isSubmitting) return;

                                setState(() {
                                  if (isMarkedForReview) {
                                    markedForReview.remove(questionId);
                                  } else {
                                    markedForReview.add(questionId);
                                  }
                                });

                                // Review Status भी Database में Save करें
                                _queueAnswerSave(questionId).catchError((error) {
                                  debugPrint('REVIEW AUTO-SAVE ERROR: $error');
                                });
                              },
                              icon: Icon(
                                isMarkedForReview
                                    ? Icons.bookmark_remove
                                    : Icons.bookmark_add,
                                color: this.context.tk.accent,
                                size: 18,
                              ),
                              label: Text(
                                isMarkedForReview ? 'Remove' : 'Review',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),

                            TextButton.icon(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                minimumSize: const Size(0, 32),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () => showReportQuestionSheet(context, questionId: questionId),
                              icon: Icon(Icons.flag_outlined, color: this.context.tk.error, size: 17),
                              label: const Text('Report', style: TextStyle(fontSize: 11)),
                            ),
                            // Reset Button
                            if (selectedOptionId != null)
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  minimumSize: const Size(0, 32),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () {
                                  if (isSubmitting) return;

                                  setState(() {
                                    selectedAnswers.remove(questionId);
                                  });

                                  // Null Answer Save करने से पुराना चयन हट जाएगा
                                  _queueAnswerSave(questionId).catchError((error) {
                                    debugPrint('RESET ANSWER SAVE ERROR: $error');
                                  });
                                },
                                icon: Icon(Icons.refresh, size: 18),
                                label: Text(
                                  'Reset',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                          ],
                        ),

                        Text(
                          'अपना सही उत्तर चुनें:',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),

                        // सभी Options दिखाएँ
                        ...options.map((option) {
                          final optionId = option['id'] as String;
                          final isSelected = selectedOptionId == optionId;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? this.context.tk.primarySoft
                                  : this.context.tk.surface,
                              border: Border.all(
                                color: isSelected
                                    ? this.context.tk.primary
                                    : this.context.tk.border,
                                width: isSelected ? 2 : 1,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),

                            // Option Select करने के लिए Radio Group
                            child: RadioGroup<String>(
                              groupValue: selectedOptionId,
                              onChanged: (value) {
                                if (value == null || isSubmitting) return;

                                setState(() {
                                  selectedAnswers[questionId] = value;
                                });

                                // चुना हुआ Answer Database में Save करें
                                _queueAnswerSave(questionId).catchError((error) {
                                  // Auto-Save असफल होने पर Debug Console में Error दिखाएँ
                                  debugPrint('ANSWER AUTO-SAVE ERROR: $error');
                                });
                              },
                              child: RadioListTile<String>(
                                value: optionId,
                                activeColor: this.context.tk.primary,
                                title: Text(
                                  getLocalizedText(
                                    option,
                                    hindiKey: 'option_text_hi',
                                    englishKey: 'option_text_en',
                                    fallbackKey: 'option_text',
                                    isHindi: _isQuestionHindi,
                                  ),
                                  style: TextStyle(
                                    fontSize: 15 * _questionFontScale,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),

                // तीनों Action एक ही लाइन में: Previous, बीच में Submit, और Next।
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 1,
                        child: OutlinedButton(
                          onPressed: currentIndex == 0 ? null : previousQuestion,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                          ),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Previous'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 1,
                        child: ElevatedButton(
                          onPressed: isSubmitting
                              ? null
                              : () => showSubmitConfirmation(questions),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: this.context.tk.accent,
                            foregroundColor: this.context.tk.onPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                          ),
                          child: isSubmitting
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: this.context.tk.onPrimary,
                                  ),
                                )
                              : const FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('Submit Test'),
                                ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 1,
                        child: ElevatedButton(
                          onPressed: currentIndex == questions.length - 1
                              ? null
                              : () => nextQuestion(questions.length),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: this.context.tk.primary,
                            foregroundColor: this.context.tk.onPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                          ),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Next'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}