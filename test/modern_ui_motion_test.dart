import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_palette.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/core/widgets/devotional_motion.dart';
import 'package:mobile_app/features/home/home_sadhana_card.dart';

void main() {
  testWidgets('Reveal settles in a short finite duration', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(
      body: DevotionalReveal(child: Text('Practice')),
    )));
    final opacity = find.descendant(of: find.byType(DevotionalReveal), matching: find.byType(Opacity));
    expect(tester.widget<Opacity>(opacity).opacity, lessThan(1));
    await tester.pumpAndSettle();
    expect(tester.widget<Opacity>(opacity).opacity, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Reduce Motion renders immediately without a reveal tween', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: Scaffold(body: DevotionalReveal(child: Text('Practice'))),
    )));
    expect(find.descendant(of: find.byType(DevotionalReveal), matching: find.byType(TweenAnimationBuilder<double>)), findsNothing);
    expect(find.text('Practice'), findsOneWidget);
  });

  testWidgets('Weekly strip uses actual saved dates and excludes future dates', (tester) async {
    final today = DateTime(2026, 12, 23); // Wednesday
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: WeeklyPracticeStrip(
      today: today, todaySubmitted: true, history: const [
        {'entryDate':'2026-12-21T00:00:00.000Z'},
        {'entryDate':'2026-12-24T00:00:00.000Z'},
        {'entryDate':'invalid'},
      ],
    ))));
    expect(find.byIcon(Icons.check), findsNWidgets(2));
    expect(find.text('24'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Saved practice summary supports all colour themes and enlarged text', (tester) async {
    for (final appearance in AppAppearance.values) {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.forAppearance(appearance),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5), disableAnimations: true),
          child: Scaffold(body: SingleChildScrollView(child: Center(child: SizedBox(
            width: 320,
            child: SavedSadhanaSummary(
              entry: const {'japaRounds': 12, 'japaTarget': 16, 'readingMinutes': 20},
              libraryMinutes: 10,
              today: DateTime(2026, 12, 23), recordedDays: const [], onOpen: () {},
            ),
          )))),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('12/16'), findsOneWidget);
      expect(find.text('Update Sadhana'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: appearance.label);
    }
  });
}
