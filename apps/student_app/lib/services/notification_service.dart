import 'package:supabase_flutter/supabase_flutter.dart';

// Supabase के सुरक्षित RPC Functions से Notifications प्राप्त और Read Mark करें
class NotificationService {
  // Supabase Client
  final SupabaseClient _supabase = Supabase.instance.client;

  // Login Student के लिए उपलब्ध Notifications प्राप्त करें
  Future<List<Map<String, dynamic>>> getNotifications() async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('कृपया पहले Login करें।');
    }

    // RPC Function Published, Scheduled, Expired और Exam-wise Access जाँचती है
    final response = await _supabase.rpc('get_student_announcements');

    // RPC से मिली Rows को Screen के उपयोग योग्य Map में बदलें
    return (response as List)
        .map<Map<String, dynamic>>(
          (item) => Map<String, dynamic>.from(item as Map),
        )
        .toList();
  }

  // Notification खोलने पर Database में Read Status सेव करें
  Future<void> markAsRead(String announcementId) async {
    final user = _supabase.auth.currentUser;

    if (user == null) {
      throw Exception('कृपया पहले Login करें।');
    }

    // RPC Function Student की पहचान और Announcement की उपलब्धता स्वयं जाँचती है
    await _supabase.rpc(
      'mark_announcement_read',
      params: {
        'p_announcement_id': announcementId,
      },
    );
  }
}