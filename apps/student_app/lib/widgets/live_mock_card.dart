import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../screens/test_screen.dart';
import '../services/language_service.dart';

class LiveMockCard extends StatefulWidget {
  const LiveMockCard({super.key});

  @override
  State<LiveMockCard> createState() => _LiveMockCardState();
}

class _LiveMockCardState extends State<LiveMockCard> {
  List<Map<String, dynamic>> _mocks = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await Supabase.instance.client.rpc('get_live_mocks');
      if (!mounted) return;
      setState(() => _mocks = List<Map<String, dynamic>>.from(data as List));
    } catch (error) {
      debugPrint('LIVE MOCK ERROR: $error');
    }
  }

  String _time(String value) {
    final d = DateTime.parse(value).toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }

  Future<void> _open(Map<String, dynamic> m) async {
    await _load(); // ताज़ा Status
    if (!mounted) return;
    final fresh = _mocks.where((x) => x['test_id'] == m['test_id']).firstOrNull;
    if (fresh == null || fresh['is_open'] != true || fresh['my_rank'] != null) return;
    final language = LanguageService.of(context);
    final start = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(fresh['title'].toString()),
        content: Text(language.text(
          hi: '${fresh['duration_minutes']} मिनट का टेस्ट। Rank सिर्फ पहले प्रयास से बनेगी। Live समय खत्म होने से पहले Submit करें।',
          en: '${fresh['duration_minutes']} minute test. Only your first attempt is ranked. Submit before the live window ends.',
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(language.text(hi: 'रद्द करें', en: 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(language.text(hi: 'शुरू करें', en: 'Start'))),
        ],
      ),
    );
    if (start != true || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => TestScreen(
        testId: fresh['test_id'].toString(),
        testTitle: fresh['title'].toString(),
        durationMinutes: (fresh['duration_minutes'] as num).toInt(),
        totalMarks: (fresh['total_marks'] as num).toInt(),
      ),
    ));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final language = LanguageService.of(context);
    return Column(
      children: [
        for (final m in _mocks)
          Card(
            margin: const EdgeInsets.only(bottom: 14),
            child: ListTile(
              leading: const Icon(Icons.emoji_events_rounded, size: 34),
              title: Text(m['title'].toString()),
              subtitle: Text(m['my_rank'] != null
                  ? language.text(
                      hi: 'आपकी Rank: ${m['my_rank']} / ${m['participants']}',
                      en: 'Your rank: ${m['my_rank']} / ${m['participants']}')
                  : m['is_open'] == true
                      ? language.text(hi: 'अभी LIVE • ${_time(m['ends_at'])} तक', en: 'LIVE now • till ${_time(m['ends_at'])}')
                      : language.text(hi: 'समय: ${_time(m['starts_at'])} से ${_time(m['ends_at'])}', en: 'Window: ${_time(m['starts_at'])} to ${_time(m['ends_at'])}')),
              onTap: () => _open(m),
            ),
          ),
      ],
    );
  }
}