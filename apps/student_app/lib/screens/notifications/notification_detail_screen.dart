part of '../notifications_screen.dart';

class NotificationDetailScreen extends StatelessWidget {
  const NotificationDetailScreen({
    super.key,
    required this.notification,
  });

  final Map<String, dynamic> notification;

  String _text(BuildContext context, String hiKey, String enKey) {
    final language = LanguageService.of(context);
    final hindi =
        (notification[hiKey] ?? notification[enKey] ?? '').toString();
    final english =
        (notification[enKey] ?? notification[hiKey] ?? '').toString();
    return language.text(hi: hindi, en: english);
  }

  Color _priorityColor(BuildContext context, String priority) {
    switch (priority) {
      case 'urgent':
        return context.tk.error;
      case 'important':
        return context.tk.warning;
      default:
        return context.tk.primary;
    }
  }

  String _priorityLabel(BuildContext context, String priority) {
    final language = LanguageService.of(context);
    switch (priority) {
      case 'urgent':
        return language.text(hi: 'अति महत्वपूर्ण', en: 'Urgent');
      case 'important':
        return language.text(hi: 'महत्वपूर्ण', en: 'Important');
      default:
        return language.text(hi: 'सामान्य', en: 'Normal');
    }
  }

  String _dateText(BuildContext context) {
    final value = notification['published_at'];
    if (value == null) return '';

    final date = DateTime.tryParse(value.toString())?.toLocal();
    if (date == null) return '';

    final dateText =
        '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
    final timeText =
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
    return '$dateText • $timeText';
  }

  @override
  Widget build(BuildContext context) {
    final language = LanguageService.of(context);
    final priority = (notification['priority'] ?? 'normal').toString();
    final priorityColor = _priorityColor(context, priority);
    final date = _dateText(context);
    final title = _text(context, 'title_hi', 'title_en');
    final body = _text(context, 'body_hi', 'body_en');

    return Scaffold(
      backgroundColor: context.tk.background,
      appBar: AppBar(
        backgroundColor: context.tk.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          language.text(hi: 'सूचना का विवरण', en: 'Notification Details'),
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [context.tk.primary, context.tk.primary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 54,
                    width: 54,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.notifications_active_rounded,
                      color: Colors.white,
                      size: 29,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: priorityColor.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      _priorityLabel(context, priority),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      height: 1.3,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (date.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          color: Colors.white70,
                          size: 16,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          date,
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(19),
              decoration: BoxDecoration(
                color: context.tk.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.tk.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    language.text(hi: 'पूरा संदेश', en: 'Full Message'),
                    style: TextStyle(
                      color: context.tk.primary,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 13),
                  Text(
                    body.isEmpty
                        ? language.text(
                            hi: 'इस सूचना में कोई अतिरिक्त विवरण नहीं है।',
                            en: 'There is no additional message in this notification.',
                          )
                        : body,
                    style: TextStyle(
                      color: context.tk.textPrimary,
                      fontSize: 15,
                      height: 1.7,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.tk.primarySoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.mark_email_read_outlined,
                    color: context.tk.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      language.text(
                        hi: 'यह सूचना पढ़ी गई के रूप में Mark है।',
                        en: 'This notification is marked as read.',
                      ),
                      style: TextStyle(
                        color: context.tk.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.arrow_back_rounded),
                label: Text(
                  language.text(hi: 'सूचनाओं पर वापस जाएँ', en: 'Back to Notifications'),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.tk.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}