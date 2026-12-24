import '../../data/models/user_model.dart';

String leadershipDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

int? recordedNumber(Object? value) =>
    value is num && value.isFinite && value >= 0 ? value.toInt() : null;

int requiredNumber(Object? value) =>
    recordedNumber(value) ?? (throw const FormatException('Invalid leadership metrics'));

class PracticeTotals {
  const PracticeTotals(this.submitted, this.rounds, this.readingMinutes, this.hearingMinutes);
  final int submitted, rounds, readingMinutes;
  final int? hearingMinutes;
  factory PracticeTotals.fromJson(Map<String, dynamic> json) => PracticeTotals(
    requiredNumber(json['submitted']), requiredNumber(json['rounds']),
    requiredNumber(json['readingMinutes']), recordedNumber(json['hearingMinutes']),
  );
  double? get averageRounds => submitted == 0 ? null : rounds / submitted;
}

class TrendDay {
  const TrendDay({required this.day, required this.submitted, this.rounds,
    this.readingMinutes, this.hearingMinutes});
  final String day;
  final int submitted;
  final int? rounds, readingMinutes, hearingMinutes;
  factory TrendDay.fromJson(Map<String, dynamic> json) {
    final t = PracticeTotals.fromJson(json);
    return TrendDay(day: json['day'] as String, submitted: t.submitted,
      rounds: t.submitted == 0 ? null : t.rounds,
      readingMinutes: t.readingMinutes, hearingMinutes: t.hearingMinutes);
  }
}

class LeadershipMember {
  const LeadershipMember(this.user, this.totals, this.submittedToday, this.lastRecordedDay);
  final UserModel user;
  final PracticeTotals totals;
  final bool submittedToday;
  final String? lastRecordedDay;
  factory LeadershipMember.fromJson(Map<String, dynamic> json) => LeadershipMember(
    UserModel.fromJson(json), PracticeTotals.fromJson(json),
    json['submittedToday'] == true, json['lastRecordedDay'] as String?,
  );
  bool matches(String query) {
    final needle = query.trim().toLowerCase();
    return [user.fullName, user.email ?? '', user.phone ?? '']
        .any((value) => value.toLowerCase().contains(needle));
  }
}

class LeadershipOverview {
  const LeadershipOverview({required this.fromDay, required this.toDay, required this.days,
    required this.submittedToday, required this.totals, required this.timeline, required this.members});
  final String fromDay, toDay;
  final int days, submittedToday;
  final PracticeTotals totals;
  final List<TrendDay> timeline;
  final List<LeadershipMember> members;
  factory LeadershipOverview.fromJson(Map<String, dynamic> json, String day, int days) {
    final members = (json['members'] as List)
        .map((row) => LeadershipMember.fromJson(Map<String, dynamic>.from(row as Map))).toList();
    final timeline = (json['timeline'] as List)
        .map((row) => TrendDay.fromJson(Map<String, dynamic>.from(row as Map))).toList();
    final submitted = requiredNumber(json['submittedToday']);
    if (json['toDay'] != day || json['days'] != days ||
        timeline.length != days || timeline.last.day != day ||
        members.length != json['memberCount'] || submitted > members.length ||
        members.map((m) => m.user.id).toSet().length != members.length ||
        members.any((m) => m.user.role != 'DEVOTEE')) {
      throw const FormatException('Unexpected leadership response');
    }
    return LeadershipOverview(fromDay: json['fromDay'] as String, toDay: day,
      days: days, submittedToday: submitted, totals: PracticeTotals.fromJson(
        Map<String, dynamic>.from(json['totals'] as Map)),
      timeline: timeline, members: members);
  }
}

/// Existing individual history contains only submitted days. Do not infer
/// missing practice, and do not represent absent library-only rows as zero.
List<TrendDay> memberTrendDays(List<dynamic> entries, DateTime from, DateTime to) {
  final end = DateTime.utc(to.year, to.month, to.day);
  final start = DateTime.utc(from.year, from.month, from.day);
  final length = (end.difference(start).inDays + 1).clamp(1, 30).toInt();
  final byDay = <String, Map>{};
  for (final entry in entries) {
    if (entry is Map && entry['entryDate'] is String) {
      byDay[(entry['entryDate'] as String).split('T').first] = entry;
    }
  }
  return List.generate(length, (i) {
    final day = leadershipDay(end.subtract(Duration(days: length - i - 1)));
    final row = byDay[day];
    if (row == null) return TrendDay(day: day, submitted: 0);
    final hearing = ['hearingPrabhupadaMinutes', 'hearingGuruMinutes', 'hearingOtherMinutes']
        .map((key) => recordedNumber(row[key])).whereType<int>().toList();
    return TrendDay(day: day, submitted: 1, rounds: recordedNumber(row['japaRounds']),
      readingMinutes: recordedNumber(row['totalReadingMinutes'] ?? row['readingMinutes']),
      hearingMinutes: hearing.isEmpty ? null : hearing.fold<int>(0, (sum, n) => sum + n));
  });
}
