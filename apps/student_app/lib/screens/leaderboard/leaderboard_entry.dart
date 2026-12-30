part of '../leaderboard_screen.dart';

class _LeaderboardEntry {
  final String userId;
  final String fullName;
  final int testsCount;
  final double obtainedMarks;
  final double totalMarks;
  final int correctAnswers;
  final int wrongAnswers;
  final int attemptedQuestions;
  final double accuracy;
  final double scorePercentage;
  final int timeTakenSeconds;
  final bool isCurrentUser;
  int rank;

  _LeaderboardEntry({
    required this.userId,
    required this.fullName,
    required this.testsCount,
    required this.obtainedMarks,
    required this.totalMarks,
    required this.correctAnswers,
    required this.wrongAnswers,
    required this.attemptedQuestions,
    required this.accuracy,
    required this.scorePercentage,
    required this.timeTakenSeconds,
    required this.isCurrentUser,
  }) : rank = 0;

  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'TK';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory _LeaderboardEntry.fromMap(
    Map<String, dynamic> map, {
    required String currentUserId,
  }) {
    final uid = (map['user_id'] ?? '').toString();
    final obtained = (map['obtained_marks'] as num?)?.toDouble() ?? 0.0;
    final total = (map['total_marks'] as num?)?.toDouble() ?? 0.0;
    final attempted = (map['attempted_questions'] as num?)?.toInt() ?? 0;
    final correct = (map['correct_answers'] as num?)?.toInt() ?? 0;
    final wrong = (map['wrong_answers'] as num?)?.toInt() ?? 0;
    final acc = (map['accuracy'] as num?)?.toDouble() ??
        (attempted > 0 ? (correct / attempted) * 100.0 : 0.0);
    final pct = total > 0 ? (obtained / total) * 100.0 : 0.0;
    final name = (map['full_name'] ?? '').toString().trim();

    return _LeaderboardEntry(
      userId: uid,
      fullName: name.isNotEmpty
          ? name
          : (uid == currentUserId
              ? 'You'
              : 'Aspirant #${uid.substring(0, uid.length >= 4 ? 4 : uid.length).toUpperCase()}'),
      testsCount: (map['tests_count'] as num?)?.toInt() ?? 1,
      obtainedMarks: obtained,
      totalMarks: total,
      correctAnswers: correct,
      wrongAnswers: wrong,
      attemptedQuestions: attempted,
      accuracy: acc,
      scorePercentage: pct,
      timeTakenSeconds: (map['time_taken_seconds'] as num?)?.toInt() ?? 0,
      isCurrentUser: uid == currentUserId,
    );
  }
}