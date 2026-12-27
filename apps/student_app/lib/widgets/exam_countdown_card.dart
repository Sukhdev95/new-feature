import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/language_service.dart';

// Student अपनी Exam और तारीख खुद चुनता है (Phone में Save होती है)।
class ExamCountdownCard extends StatefulWidget {
  const ExamCountdownCard({super.key});

  @override
  State<ExamCountdownCard> createState() => _ExamCountdownCardState();
}

class _ExamCountdownCardState extends State<ExamCountdownCard> {
  String? _name;
  DateTime? _date;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _name = prefs.getString('countdown_name');
      _date = DateTime.tryParse(prefs.getString('countdown_date') ?? '');
    });
  }

  Future<void> _edit() async {
    final language = LanguageService.of(context);
    var typed = _name ?? '';
    final name = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(language.text(hi: 'परीक्षा का नाम', en: 'Exam name')),
        content: TextFormField(
          initialValue: typed,
          maxLength: 40,
          autofocus: true,
          onChanged: (value) => typed = value,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: Text(language.text(hi: 'रद्द करें', en: 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dialog, typed.trim()), child: Text(language.text(hi: 'आगे', en: 'Next'))),
        ],
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;

    final today = DateUtils.dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: _date != null && !_date!.isBefore(today) ? _date! : today,
      firstDate: today,
      lastDate: DateTime(today.year + 3),
    );
    if (date == null) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('countdown_name', name);
    await prefs.setString('countdown_date', date.toIso8601String());
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final language = LanguageService.of(context);
    var title = language.text(hi: 'अपनी परीक्षा की तारीख जोड़ें', en: 'Add your exam date');
    var subtitle = language.text(hi: 'बचे हुए दिन यहाँ दिखेंगे', en: 'See the days left here');

    if (_name != null && _date != null) {
      // UTC से दिन गिनें ताकि समय का फ़र्क न पड़े
      final now = DateTime.now();
      final days = DateTime.utc(_date!.year, _date!.month, _date!.day)
          .difference(DateTime.utc(now.year, now.month, now.day))
          .inDays;
      title = _name!;
      subtitle = days > 0
          ? language.text(hi: '$days दिन बाकी', en: '$days days left')
          : days == 0
              ? language.text(hi: 'आज परीक्षा है। शुभकामनाएँ!', en: 'Exam is today. All the best!')
              : language.text(hi: 'नई तारीख जोड़ें', en: 'Add a new date');
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: ListTile(
        leading: const Icon(Icons.event_rounded, size: 34),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.edit_calendar_rounded),
        onTap: _edit,
      ),
    );
  }
}