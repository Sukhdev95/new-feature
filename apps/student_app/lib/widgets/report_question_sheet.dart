import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../screens/testkosh_theme.dart';
import '../services/language_service.dart';
Future<void> showReportQuestionSheet(
  BuildContext context, {
  required String questionId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.tk.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _ReportQuestionSheet(questionId: questionId),
  );
}
class _ReportQuestionSheet extends StatefulWidget {
  final String questionId;
  const _ReportQuestionSheet({required this.questionId});
  @override
  State<_ReportQuestionSheet> createState() => _ReportQuestionSheetState();
}
class _ReportQuestionSheetState extends State<_ReportQuestionSheet> {
  final TextEditingController _noteController = TextEditingController();
  String _reason = 'wrong_answer';
  bool _submitting = false;
  String? _error;
  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }
  String _reasonLabel(String key, LanguageService language) {
    switch (key) {
      case 'wrong_answer':
        return language.text(hi: 'गलत उत्तर कुंजी', en: 'Wrong Answer');
      case 'typo':
        return language.text(hi: 'वर्तनी / टाइपिंग त्रुटि', en: 'Typo / Formatting');
      case 'translation_issue':
        return language.text(hi: 'अनुवाद में अंतर', en: 'Translation Issue');
      default:
        return language.text(hi: 'अन्य समस्या', en: 'Other');
    }
  }
  Future<void> _submit(LanguageService language) async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.rpc(
        'submit_question_report',
        params: {
          'p_question_id': widget.questionId,
          'p_reason': _reason,
          'p_note': _noteController.text.trim().isEmpty
              ? null
              : _noteController.text.trim(),
        },
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              language.text(
                hi: 'रिपोर्ट भेज दी गई। एडमिन टीम इसकी जाँच करेगी।',
                en: 'Report submitted. Our admin team will review this question.',
              ),
            ),
          ),
        );
    } catch (error) {
      debugPrint('REPORT ERROR: $error');
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = language.text(
          hi: 'रिपोर्ट सबमिट नहीं हो सकी। इंटरनेट जाँचकर दोबारा प्रयास करें।',
          en: 'Could not submit report. Please check your connection and retry.',
        );
      });
    }
  }
  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final language = LanguageService.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 16, 18, 18 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.flag_rounded, color: tk.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      language.text(hi: 'प्रश्न की रिपोर्ट करें', en: 'Report Question'),
                      style: TextStyle(
                        color: tk.textPrimary,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final key in const [
                    'wrong_answer',
                    'typo',
                    'translation_issue',
                    'other',
                  ])
                    ChoiceChip(
                      selected: _reason == key,
                      label: Text(_reasonLabel(key, language)),
                      selectedColor: tk.primarySoft,
                      backgroundColor: tk.surfaceSoft,
                      labelStyle: TextStyle(
                        color: _reason == key ? tk.primary : tk.textSecondary,
                        fontSize: 12,
                        fontWeight: _reason == key ? FontWeight.w700 : FontWeight.w500,
                      ),
                      onSelected: (_) => setState(() => _reason = key),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _noteController,
                maxLines: 3,
                maxLength: 500,
                enabled: !_submitting,
                decoration: InputDecoration(
                  hintText: language.text(
                    hi: 'सही उत्तर या त्रुटि का संक्षिप्त विवरण (वैकल्पिक)...',
                    en: 'Optional note about the issue or source...',
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(_error!, style: TextStyle(color: tk.error, fontSize: 12)),
              ],
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _submitting ? null : () => _submit(language),
                icon: const Icon(Icons.send_rounded, size: 17),
                label: Text(
                  language.text(hi: 'रिपोर्ट भेजें', en: 'Submit Report'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
