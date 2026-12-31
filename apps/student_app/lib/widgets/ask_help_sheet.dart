import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../screens/testkosh_theme.dart';
import '../services/language_service.dart';

const String _supportEmail = 'testkosh.app@gmail.com';

Future<void> showAskHelpSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.tk.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => const _AskHelpSheet(),
  );
}

class _AskHelpSheet extends StatefulWidget {
  const _AskHelpSheet();

  @override
  State<_AskHelpSheet> createState() => _AskHelpSheetState();
}

class _AskHelpSheetState extends State<_AskHelpSheet> {
  final TextEditingController _messageController = TextEditingController();
  String _selectedTopic = 'app_issue';
  String? _errorText;
  bool _sending = false;
  List<Map<String, dynamic>> _myTickets = const [];
  bool _loadingTickets = false;

  @override
  void initState() {
    super.initState();
    _loadMyTickets();
  }

  Future<void> _loadMyTickets() async {
    User? user;
    try {
      user = Supabase.instance.client.auth.currentUser;
    } catch (_) {
      user = null;
    }
    if (user == null) return;

    setState(() => _loadingTickets = true);
    try {
      final rows = await Supabase.instance.client
          .from('support_feedback')
          .select('id,category,subject,message,status,admin_note,created_at')
          .eq('user_id', user.id)
          .order('created_at', ascending: false)
          .limit(5);
      if (!mounted) return;
      setState(() {
        _myTickets = (rows as List).cast<Map<String, dynamic>>();
      });
    } catch (_) {
      // Gracefully keep hidden if migration is not applied yet.
    } finally {
      if (mounted) setState(() => _loadingTickets = false);
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  String _topicLabel(String key, LanguageService language) {
    switch (key) {
      case 'app_issue':
        return language.text(hi: 'ऐप में समस्या', en: 'App Issue');
      case 'question_error':
        return language.text(hi: 'प्रश्न / उत्तर त्रुटि', en: 'Question Error');
      case 'account_help':
        return language.text(hi: 'अकाउंट सहायता', en: 'Account Help');
      default:
        return language.text(hi: 'सुझाव / अन्य', en: 'Suggestion / Other');
    }
  }

  Future<void> _sendHelpRequest(LanguageService language) async {
    final message = _messageController.text.trim();
    if (message.length < 5) {
      setState(() {
        _errorText = language.text(
          hi: 'कृपया अपनी समस्या कम से कम 5 अक्षरों में लिखें।',
          en: 'Please describe your issue in at least 5 characters.',
        );
      });
      return;
    }

    setState(() {
      _sending = true;
      _errorText = null;
    });

    User? user;
    try {
      user = Supabase.instance.client.auth.currentUser;
    } catch (_) {
      user = null;
    }

    final topicTitle = _topicLabel(_selectedTopic, language);

    // Save ticket directly to Supabase support_feedback when logged in.
    if (user != null) {
      final dbCategory = switch (_selectedTopic) {
        'app_issue' => 'bug',
        'question_error' => 'question_error',
        'account_help' => 'account_help',
        _ => 'suggestion',
      };
      try {
        await Supabase.instance.client.from('support_feedback').insert({
          'user_id': user.id,
          'category': dbCategory,
          'subject': topicTitle,
          'message': message,
          'screen_context': 'profile_help_sheet',
        });
        if (!mounted) return;
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pop(context);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                language.text(
                  hi: 'आपका संदेश मिल गया है। टीम जल्द ही इसकी जाँच करेगी।',
                  en: 'Your ticket has been submitted. Our team will review it soon.',
                ),
              ),
            ),
          );
        return;
      } catch (e) {
        debugPrint('SUPPORT TICKET INSERT FAILED (falling back to email): $e');
      }
    }

    final subject = Uri.encodeComponent('[TestKosh Help] $topicTitle');
    final body = Uri.encodeComponent(
      'Category: $topicTitle\n'
      'Student Email: ${user?.email ?? 'Not logged in'}\n'
      'User ID: ${user?.id ?? 'N/A'}\n\n'
      'Message:\n$message',
    );
    final mailUri = Uri.parse('mailto:$_supportEmail?subject=$subject&body=$body');

    try {
      final launched = await launchUrl(
        mailUri,
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      if (launched) {
        Navigator.pop(context);
      } else {
        setState(() {
          _sending = false;
          _errorText = language.text(
            hi: 'ईमेल ऐप नहीं खुल सका। नीचे से सपोर्ट ईमेल कॉपी करके संदेश भेजें।',
            en: 'Could not open email app. Copy the support email below.',
          );
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _errorText = language.text(
          hi: 'ईमेल ऐप उपलब्ध नहीं है। नीचे से सपोर्ट ईमेल कॉपी करें।',
          en: 'No email app found. Please copy the support email below.',
        );
      });
    }
  }

  Future<void> _copyEmail(LanguageService language) async {
    await Clipboard.setData(const ClipboardData(text: _supportEmail));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            language.text(
              hi: 'सपोर्ट ईमेल कॉपी हो गया: $_supportEmail',
              en: 'Support email copied: $_supportEmail',
            ),
          ),
        ),
      );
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
                  Container(
                    height: 38,
                    width: 38,
                    decoration: BoxDecoration(
                      color: tk.primarySoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(Icons.support_agent_rounded, color: tk.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          language.text(hi: 'मदद / समस्या बताएँ', en: 'Ask & Support'),
                          style: TextStyle(
                            color: tk.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          language.text(
                            hi: 'ऐप या टेस्ट से जुड़ी किसी भी समस्या की जानकारी दें',
                            en: 'Report an app issue or ask for help',
                          ),
                          style: TextStyle(color: tk.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final key in const [
                    'app_issue',
                    'question_error',
                    'account_help',
                    'other',
                  ])
                    ChoiceChip(
                      selected: _selectedTopic == key,
                      label: Text(_topicLabel(key, language)),
                      selectedColor: tk.primarySoft,
                      backgroundColor: tk.surfaceSoft,
                      labelStyle: TextStyle(
                        color: _selectedTopic == key ? tk.primary : tk.textSecondary,
                        fontSize: 12,
                        fontWeight:
                            _selectedTopic == key ? FontWeight.w700 : FontWeight.w500,
                      ),
                      onSelected: (_) => setState(() => _selectedTopic = key),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _messageController,
                maxLines: 4,
                enabled: !_sending,
                decoration: InputDecoration(
                  hintText: language.text(
                    hi: 'यहाँ अपनी समस्या या प्रश्न विस्तार से लिखें...',
                    en: 'Describe your issue or question here...',
                  ),
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorText!,
                  style: TextStyle(color: tk.error, fontSize: 12),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _copyEmail(language),
                      icon: const Icon(Icons.copy_rounded, size: 17),
                      label: Text(
                        language.text(hi: 'ईमेल कॉपी', en: 'Copy Email'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _sending ? null : () => _sendHelpRequest(language),
                      icon: const Icon(Icons.send_rounded, size: 17),
                      label: Text(
                        language.text(hi: 'भेजें', en: 'Send'),
                      ),
                    ),
                  ),
                ],
              ),
              if (_loadingTickets) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(minHeight: 2),
              ] else if (_myTickets.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  language.text(hi: 'आपके पिछले संदेश', en: 'My Recent Tickets'),
                  style: TextStyle(
                    color: tk.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                for (final ticket in _myTickets) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: tk.surfaceSoft,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: tk.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                (ticket['subject'] ?? '').toString(),
                                style: TextStyle(
                                  color: tk.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: ticket['status'] == 'resolved'
                                    ? tk.primarySoft
                                    : tk.border.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                switch (ticket['status']) {
                                  'resolved' => language.text(hi: 'हल हुआ', en: 'Resolved'),
                                  'in_review' => language.text(hi: 'जाँच में', en: 'In Review'),
                                  _ => language.text(hi: 'खुला', en: 'Open'),
                                },
                                style: TextStyle(
                                  color: ticket['status'] == 'resolved'
                                      ? tk.primary
                                      : tk.textSecondary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          (ticket['message'] ?? '').toString(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: tk.textSecondary, fontSize: 11.5),
                        ),
                        if ((ticket['admin_note'] ?? '').toString().trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${language.text(hi: 'जवाब', en: 'Note')}: ${ticket['admin_note']}',
                            style: TextStyle(
                              color: tk.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}