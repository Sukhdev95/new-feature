import 'package:material_ui/material_ui.dart';
import 'testkosh_theme.dart';

import '../services/notification_service.dart';
import '../services/language_service.dart';

// विद्यार्थी के लिए Notifications की आधुनिक और Bilingual Screen
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final NotificationService _service = NotificationService();
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _notifications = [];
  bool _loading = true;
  bool _markingAllRead = false;
  String? _error;
  String _selectedFilter = 'all';
  String _priorityFilter = 'all'; // all | urgent | important | normal

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Supabase RPC से Notifications Load करें
  Future<void> _loadNotifications() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final data = await _service.getNotifications();
      if (!mounted) return;

      setState(() {
        _notifications = data;
        _loading = false;
      });
    } catch (error) {
      debugPrint('Notifications Load Error: $error');
      if (!mounted) return;

      setState(() {
        _error = 'सूचनाएँ लोड नहीं हो सकीं। कृपया Internet जाँचकर पुनः प्रयास करें।';
        _loading = false;
      });
    }
  }

  // वर्तमान App Language के अनुसार Hindi या English Text चुनें
  String _localizedText(
    BuildContext context,
    Map<String, dynamic> item,
    String hindiKey,
    String englishKey,
  ) {
    final language = LanguageService.of(context);
    final hindi = (item[hindiKey] ?? item[englishKey] ?? '').toString();
    final english = (item[englishKey] ?? item[hindiKey] ?? '').toString();
    return language.text(hi: hindi, en: english);
  }

  // Notification को Read Mark करके अलग Detail Screen खोलें
  Future<void> _openNotification(Map<String, dynamic> item) async {
    try {
      if (item['is_read'] != true) {
        await _service.markAsRead(item['id'].toString());
        if (!mounted) return;

        setState(() {
          item['is_read'] = true;
        });
      }

      if (!mounted) return;

      // Detail Screen को independent data दें ताकि list state सुरक्षित रहे।
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => NotificationDetailScreen(
            notification: Map<String, dynamic>.from(item),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      final language = LanguageService.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            language.text(
              hi: 'सूचना खोली नहीं जा सकी। कृपया दोबारा प्रयास करें।',
              en: 'Could not open notification. Please try again.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _markAllAsRead() async {
    if (_markingAllRead) return;
    final unreadItems =
        _notifications.where((item) => item['is_read'] != true).toList();
    if (unreadItems.isEmpty) return;

    setState(() => _markingAllRead = true);
    try {
      await Future.wait(
        unreadItems.map((item) => _service.markAsRead(item['id'].toString())),
      );
      if (!mounted) return;
      setState(() {
        for (final item in _notifications) {
          item['is_read'] = true;
        }
      });
    } catch (_) {
      if (!mounted) return;
      final language = LanguageService.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            language.text(
              hi: 'सभी सूचनाएँ पढ़ी हुई मार्क नहीं हो सकीं।',
              en: 'Could not mark all notifications as read.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _markingAllRead = false);
    }
  }

  Color _priorityColor(BuildContext context, String priority) {
    switch (priority) {
      case 'urgent':
        return this.context.tk.error;
      case 'important':
        return this.context.tk.warning;
      default:
        return this.context.tk.primary;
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

  String _formatDate(dynamic value, BuildContext context) {
    if (value == null) return '';
    final date = DateTime.tryParse(value.toString())?.toLocal();
    if (date == null) return '';

    final language = LanguageService.of(context);
    final dateText =
        '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
    final timeText =
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';

    return language.text(
      hi: '$dateText • $timeText',
      en: '$dateText • $timeText',
    );
  }

  List<Map<String, dynamic>> _filteredNotifications() {
    final query = _searchController.text.trim().toLowerCase();

    return _notifications.where((item) {
      final isRead = item['is_read'] == true;
      final matchesFilter = _selectedFilter == 'all' ||
          (_selectedFilter == 'unread' && !isRead) ||
          (_selectedFilter == 'read' && isRead);

      final priority = (item['priority'] ?? 'normal').toString().toLowerCase();
      final matchesPriority = _priorityFilter == 'all' ||
          (_priorityFilter == 'urgent' && priority == 'urgent') ||
          (_priorityFilter == 'important' && priority == 'important') ||
          (_priorityFilter == 'normal' &&
              priority != 'urgent' &&
              priority != 'important');

      final titleHi = (item['title_hi'] ?? '').toString().toLowerCase();
      final titleEn = (item['title_en'] ?? '').toString().toLowerCase();
      final bodyHi = (item['body_hi'] ?? '').toString().toLowerCase();
      final bodyEn = (item['body_en'] ?? '').toString().toLowerCase();
      final matchesSearch = query.isEmpty ||
          titleHi.contains(query) ||
          titleEn.contains(query) ||
          bodyHi.contains(query) ||
          bodyEn.contains(query);

      return matchesFilter && matchesPriority && matchesSearch;
    }).toList();
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: context.tk.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 42, color: context.tk.primary),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: context.tk.textPrimary,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.tk.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final language = LanguageService.of(context);
    final unreadCount =
        _notifications.where((item) => item['is_read'] != true).length;
    final readCount = _notifications.length - unreadCount;
    final visibleNotifications = _filteredNotifications();

    return Scaffold(
      backgroundColor: this.context.tk.background,
      appBar: AppBar(
        backgroundColor: this.context.tk.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          language.text(hi: 'सूचनाएँ', en: 'Notifications'),
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (unreadCount > 0)
            IconButton(
              onPressed: (_loading || _markingAllRead) ? null : _markAllAsRead,
              icon: _markingAllRead
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.done_all_rounded),
              tooltip: language.text(
                hi: 'सभी पढ़ी हुई मार्क करें',
                en: 'Mark all as read',
              ),
            ),
          IconButton(
            onPressed: _loading ? null : _loadNotifications,
            icon: Icon(Icons.refresh_rounded),
            tooltip: language.text(hi: 'रिफ्रेश करें', en: 'Refresh'),
          ),
        ],
      ),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(
                color: this.context.tk.primary,
              ),
            )
          : _error != null
              ? _buildEmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: language.text(
                    hi: 'सूचनाएँ लोड नहीं हो सकीं',
                    en: 'Could not load notifications',
                  ),
                  subtitle: language.text(
                    hi: 'कृपया इंटरनेट कनेक्शन जाँचें और ऊपर Refresh दबाएँ।',
                    en: 'Please check your internet connection and tap refresh.',
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadNotifications,
                  color: this.context.tk.primary,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    children: [
                      // Unread और Total Notifications का Summary Header
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              this.context.tk.primary,
                              this.context.tk.primary,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: this.context.tk.primary
                                  .withValues(alpha: 0.14),
                              blurRadius: 12,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.notifications_active_outlined,
                                  color: Colors.white,
                                  size: 21,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  language.text(
                                    hi: 'आपकी सूचनाएँ',
                                    en: 'Your Updates',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              language.text(
                                hi: 'महत्वपूर्ण जानकारी और नवीनतम घोषणाएँ यहाँ देखें।',
                                en: 'Stay updated with important information and announcements.',
                              ),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 11),
                            Row(
                              children: [
                                _summaryItem(
                                  unreadCount.toString(),
                                  language.text(hi: 'नई सूचनाएँ', en: 'Unread'),
                                ),
                                const SizedBox(width: 28),
                                _summaryItem(
                                  _notifications.length.toString(),
                                  language.text(hi: 'कुल सूचनाएँ', en: 'Total'),
                                ),
                                const SizedBox(width: 28),
                                _summaryItem(
                                  readCount.toString(),
                                  language.text(hi: 'पढ़ी गईं', en: 'Read'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Search से Title और Message खोजें
                      TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: language.text(
                            hi: 'सूचनाएँ खोजें...',
                            en: 'Search notifications...',
                          ),
                          prefixIcon: Icon(Icons.search_rounded),
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                  icon: Icon(Icons.close_rounded),
                                ),
                          filled: true,
                          fillColor: context.tk.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // All / Unread / Read Filter
                      Wrap(
                        spacing: 9,
                        runSpacing: 8,
                        children: [
                          _filterChip(
                            value: 'all',
                            label: language.text(hi: 'सभी', en: 'All'),
                            count: _notifications.length,
                          ),
                          _filterChip(
                            value: 'unread',
                            label: language.text(hi: 'नई', en: 'Unread'),
                            count: unreadCount,
                          ),
                          _filterChip(
                            value: 'read',
                            label: language.text(hi: 'पढ़ी गईं', en: 'Read'),
                            count: readCount,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Priority Filter Chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _priorityChip(
                              value: 'all',
                              label: language.text(hi: 'सभी प्राथमिकता', en: 'All Priority'),
                            ),
                            const SizedBox(width: 7),
                            _priorityChip(
                              value: 'urgent',
                              label: language.text(hi: 'अति महत्वपूर्ण', en: 'Urgent'),
                            ),
                            const SizedBox(width: 7),
                            _priorityChip(
                              value: 'important',
                              label: language.text(hi: 'महत्वपूर्ण', en: 'Important'),
                            ),
                            const SizedBox(width: 7),
                            _priorityChip(
                              value: 'normal',
                              label: language.text(hi: 'सामान्य', en: 'Normal'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      if (_notifications.isEmpty)
                        _buildEmptyState(
                          icon: Icons.notifications_none_rounded,
                          title: language.text(
                            hi: 'अभी कोई सूचना नहीं है',
                            en: 'No notifications yet',
                          ),
                          subtitle: language.text(
                            hi: 'नई घोषणाएँ आने पर यहाँ दिखाई देंगी।',
                            en: 'New announcements will appear here.',
                          ),
                        )
                      else if (visibleNotifications.isEmpty)
                        _buildEmptyState(
                          icon: Icons.search_off_rounded,
                          title: language.text(
                            hi: 'कोई परिणाम नहीं मिला',
                            en: 'No matching notifications',
                          ),
                          subtitle: language.text(
                            hi: 'Search या Filter बदलकर देखें।',
                            en: 'Try changing your search or filter.',
                          ),
                        )
                      else ...[
                        Padding(
                          padding: const EdgeInsets.only(
                            left: 2,
                            bottom: 10,
                          ),
                          child: Text(
                            language.text(
                              hi: 'नवीनतम सूचनाएँ',
                              en: 'Recent Notifications',
                            ),
                            style: TextStyle(
                              color: this.context.tk.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        ...visibleNotifications.map(_notificationCard),
                      ],
                    ],
                  ),
                ),
    );
  }

  // Summary Header में एक आँकड़ा दिखाएँ
  Widget _summaryItem(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white70,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  // Filter Chip
  Widget _filterChip({
    required String value,
    required String label,
    required int count,
  }) {
    final selected = _selectedFilter == value;

    return ChoiceChip(
      selected: selected,
      label: Text('$label ($count)'),
      selectedColor: context.tk.primarySoft,
      backgroundColor: context.tk.surface,
      labelStyle: TextStyle(
        color: selected ? context.tk.primary : context.tk.textSecondary,
        fontWeight: selected ? FontWeight.bold : FontWeight.w500,
      ),
      side: BorderSide(
        color: selected
            ? context.tk.primary.withValues(alpha: 0.25)
            : context.tk.border,
      ),
      onSelected: (_) => setState(() => _selectedFilter = value),
    );
  }

  // Priority Filter Chip
  Widget _priorityChip({
    required String value,
    required String label,
  }) {
    final selected = _priorityFilter == value;
    final chipColor = value == 'all'
        ? context.tk.primary
        : _priorityColor(context, value);

    return ChoiceChip(
      selected: selected,
      label: Text(label),
      selectedColor: chipColor.withValues(alpha: 0.14),
      backgroundColor: context.tk.surface,
      labelStyle: TextStyle(
        color: selected ? chipColor : context.tk.textSecondary,
        fontSize: 12,
        fontWeight: selected ? FontWeight.bold : FontWeight.w500,
      ),
      side: BorderSide(
        color: selected
            ? chipColor.withValues(alpha: 0.45)
            : context.tk.border,
      ),
      onSelected: (_) => setState(() => _priorityFilter = value),
    );
  }

  // एक Notification Card
  Widget _notificationCard(Map<String, dynamic> item) {
    final isRead = item['is_read'] == true;
    final priority = (item['priority'] ?? 'normal').toString();
    final priorityColor = _priorityColor(context, priority);
    final language = LanguageService.of(context);
    final date = _formatDate(item['published_at'], context);

    return Card(
      color: context.tk.surface,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 11),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isRead
              ? context.tk.border
              : context.tk.primarySoft,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openNotification(item),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: priorityColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.notifications_active_outlined,
                  color: priorityColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _localizedText(
                              context,
                              item,
                              'title_hi',
                              'title_en',
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.tk.textPrimary,
                              fontSize: 14,
                              fontWeight:
                                  isRead ? FontWeight.w600 : FontWeight.bold,
                            ),
                          ),
                        ),
                        if (!isRead) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: context.tk.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _localizedText(
                        context,
                        item,
                        'body_hi',
                        'body_en',
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.tk.textSecondary,
                        height: 1.35,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 5,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: priorityColor.withValues(alpha: 0.09),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _priorityLabel(context, priority),
                            style: TextStyle(
                              color: priorityColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (date.isNotEmpty)
                          Text(
                            date,
                            style: TextStyle(
                              color: context.tk.textMuted,
                              fontSize: 10,
                            ),
                          ),
                        Text(
                          isRead
                              ? language.text(hi: 'पढ़ी गई', en: 'Read')
                              : language.text(hi: 'नई', en: 'New'),
                          style: TextStyle(
                            color: isRead
                                ? context.tk.success
                                : context.tk.primary,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                color: context.tk.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}


// Notification का पूरा Message पढ़ने के लिए अलग Detail Screen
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