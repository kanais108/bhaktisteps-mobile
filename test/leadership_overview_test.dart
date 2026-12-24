import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_palette.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/leadership/leadership_models.dart';
import 'package:mobile_app/features/leadership/leadership_screen.dart';
import 'package:mobile_app/features/leadership/leadership_trend.dart';

void main() {
  final sample = <String, dynamic>{
    'fromDay': '2026-12-18', 'toDay': '2026-12-24', 'days': 7,
    'memberCount': 1, 'submittedToday': 1,
    'totals': {'submitted': 2, 'rounds': 24, 'readingMinutes': 37, 'hearingMinutes': null},
    'timeline': List.generate(7, (i) => {
      'day': '2026-12-${18+i}', 'submitted': i >= 5 ? 1 : 0,
      'rounds': i == 6 ? 16 : i == 5 ? 8 : 0,
      'readingMinutes': i == 6 ? 30 : i == 4 ? 7 : 0, 'hearingMinutes': null,
    }),
    'members': [{'id': 'member', 'fullName': 'Sample devotee', 'role': 'DEVOTEE',
      'email': 'example@example.com', 'phone': null, 'submittedToday': true,
      'lastRecordedDay': '2026-12-24', 'submitted': 2, 'rounds': 24,
      'readingMinutes': 37, 'hearingMinutes': null}],
  };
  test('reads scoped overview, distinguishes missing hearing and uses recorded entry average', () {
    final result = LeadershipOverview.fromJson(sample, '2026-12-24', 7);
    expect(result.totals.averageRounds, 12);
    expect(result.totals.hearingMinutes, isNull);
    expect(result.timeline[4].rounds, isNull);
    expect(result.timeline[4].readingMinutes, 7);
    expect(result.members.single.matches('SAMPLE'), isTrue);
    expect(() => LeadershipOverview.fromJson(sample, '2026-12-25', 7), throwsFormatException);
  });
  test('individual missing entries stay unknown; combined reading is not double counted', () {
    final points = memberTrendDays([
      {'entryDate': '2026-12-24', 'japaRounds': 16, 'readingMinutes': 10,
        'totalReadingMinutes': 30, 'hearingPrabhupadaMinutes': 0},
    ], DateTime(2026, 12, 23), DateTime(2026, 12, 24));
    expect(points.first.rounds, isNull);
    expect(points.first.readingMinutes, isNull);
    expect(points.last.readingMinutes, 30);
    expect(points.last.hearingMinutes, 0);
  });
  testWidgets('overview renders in every theme at large text and supports navigation', (tester) async {
    final data = LeadershipOverview.fromJson(sample, '2026-12-24', 7);
    for (final appearance in AppAppearance.values) {
      var opened = false;
      await tester.pumpWidget(MaterialApp(theme: AppTheme.forAppearance(appearance),
        home: MediaQuery(data: const MediaQueryData(textScaler: TextScaler.linear(1.5), disableAnimations: true),
          child: Scaffold(body: SingleChildScrollView(child: Center(child: SizedBox(width: 320,
            child: LeadershipOverviewPanel(data: data, onMembers: () => opened = true))))))));
      await tester.pumpAndSettle();
      expect(find.text('1 / 1 submitted today'), findsOneWidget);
      expect(find.text('37 min'), findsOneWidget);
      await tester.ensureVisible(find.text('View my members'));
      await tester.tap(find.text('View my members'));
      expect(opened, isTrue);
      expect(tester.takeException(), isNull, reason: appearance.label);
    }
  });
  testWidgets('hearing filter shows unavailable rather than a fabricated zero', (tester) async {
    final data = LeadershipOverview.fromJson(sample, '2026-12-24', 7);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: LeadershipTrend(points: data.timeline))));
    await tester.tap(find.text('Hearing'));
    await tester.pumpAndSettle();
    expect(find.text('No recorded values for this period.'), findsOneWidget);
  });
}
