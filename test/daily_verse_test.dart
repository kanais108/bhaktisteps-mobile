import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/home/daily_verse_card.dart';

Map<String, dynamic> response(String day) => {
  'day': day,
  'reference': 'Bhagavad-gita 4.34',
  'sanskrit': 'tad viddhi praṇipātena\nparipraśnena sevayā',
  'source': 'Vedabase',
  'translationUrl': 'https://vedabase.io/en/library/bg/4/34/',
};

void main() {
  const day = '2026-12-24';
  test('local civil date is sent without time or timezone', () {
    expect(dailyVerseLocalDay(DateTime(2026, 12, 24, 1)), day);
    expect(dailyVerseLocalDay(DateTime(2026, 12, 24, 23)), day);
  });

  test('canonical official source and Sanskrit are used; extra summaries are ignored', () {
    final source = response(day)..['meaning'] = 'Unapproved summary';
    final verse = DailyVerse.fromJson(source, day);
    expect(verse.reference, 'Bhagavad-gita 4.34');
    expect(verse.translationUrl.toString(), 'https://vedabase.io/en/library/bg/4/34/');
    expect(verse.shareText, contains('tad viddhi'));
    expect(verse.shareText, contains('Srila Prabhupada'));
    expect(verse.shareText, isNot(contains('Unapproved summary')));
  });

  test('rejects stale dates, mismatched references and noncanonical URLs', () {
    for (final url in [
      'http://vedabase.io/en/library/bg/4/34/',
      'https://vedabase.io.evil.example/en/library/bg/4/34/',
      'https://vedabase.io@evil.example/en/library/bg/4/34/',
      'https://vedabase.io/en/library/bg/4/34/?other=1',
      'https://vedabase.io/en/library/bg/4/35/',
    ]) {
      expect(() => DailyVerse.fromJson(response(day)..['translationUrl'] = url, day), throwsFormatException);
    }
    expect(() => DailyVerse.fromJson(response(day), '2026-12-25'), throwsFormatException);
    expect(() => DailyVerse.fromJson(response(day)..remove('source'), day), throwsFormatException);
  });

  testWidgets('successful card displays Sanskrit and official translation link only', (tester) async {
    final today = dailyVerseLocalDay(DateTime.now());
    await tester.pumpWidget(ProviderScope(
      overrides: [dailyVerseProvider(today).overrideWith((ref) async =>
          DailyVerse.fromJson(response(today)..['meaning'] = 'Unapproved summary', today))],
      child: const MaterialApp(home: Scaffold(body: DailyVerseCard())),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Bhagavad-gita 4.34'), findsOneWidget);
    expect(find.text('Read Srila Prabhupada’s translation'), findsOneWidget);
    expect(find.text('Unapproved summary'), findsNothing);
    expect(find.text('Short meaning'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('unavailable source offers retry and official site, not a summary', (tester) async {
    final today = dailyVerseLocalDay(DateTime.now());
    await tester.pumpWidget(ProviderScope(
      overrides: [dailyVerseProvider(today).overrideWith((ref) async => throw StateError('Unavailable'))],
      child: const MaterialApp(home: Scaffold(body: DailyVerseCard())),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Open Bhagavad-gita on Vedabase'), findsOneWidget);
    expect(find.text('Short meaning'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
