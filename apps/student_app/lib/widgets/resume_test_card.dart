import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../screens/test_screen.dart';
import '../services/language_service.dart';

// अधूरा Test होने पर ही दिखेगा।
class ResumeTestCard extends StatefulWidget {
  const ResumeTestCard({super.key});

  @override
  State<ResumeTestCard> createState() => _ResumeTestCardState();
}

class _ResumeTestCardState extends State<ResumeTestCard> {
  Map<String, dynamic>? _attempt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await Supabase.instance.client.rpc('get_resumable_test_attempt');
      if (!mounted) return;
      setState(() => _attempt = data == null ? null : Map<String, dynamic>.from(data as Map));
    } catch (error) {
      debugPrint('RESUME CARD ERROR: $error');
    }
  }

  Future<void> _open() async {
    final a = _attempt!;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TestScreen(
          testId: a['test_id'].toString(),
          testTitle: a['test_title'].toString(),
          durationMinutes: (a['duration_minutes'] as num).toInt(),
          totalMarks: (a['total_marks'] as num).toInt(),
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final a = _attempt;
    if (a == null) return const SizedBox.shrink();
    final language = LanguageService.of(context);
    final minutes = ((a['remaining_seconds'] as num) / 60).ceil();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        child: ListTile(
          leading: const Icon(Icons.play_circle_fill_rounded, size: 36),
          title: Text(language.text(hi: 'टेस्ट जारी रखें', en: 'Continue your test')),
          subtitle: Text(
            '${a['test_title']}\n${language.text(hi: 'लगभग $minutes मिनट बाकी', en: 'About $minutes min left')}',
          ),
          isThreeLine: true,
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: _open,
        ),
      ),
    );
  }
}