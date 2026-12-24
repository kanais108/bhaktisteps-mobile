import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/home/daily_verse_card.dart';

Map<String, dynamic> response(String day, {String scripture = 'bg',
  String reference = 'Bhagavad-gita 4.34', String path = 'bg/4/34'}) => {
  'day': day,
  'scripture': scripture,
  'reference': reference,
  'source': 'Vedabase',
  'translationAuthor': 'Srila Prabhupada',
  'translationUrl': 'https://vedabase.io/en/library/$path/',
};

void main() {
  const day = '2026-12-24';
  test('local civil date is sent without time or timezone', () {
    expect(dailyVerseLocalDay(DateTime(2026, 12, 24, 1)), day);
    expect(dailyVerseLocalDay(DateTime(2026, 12, 24, 23)), day);
  });

  test('all five scriptures, grouped pages and verified supplementary pages are accepted', () {
    for (final (scripture, reference, path) in [
      ('bg', 'Bhagavad-gita 1.16-18', 'bg/1/16-18'),
      ('sb', 'Srimad-Bhagavatam 10.13.64', 'sb/10/13/64'),
      ('sb', 'Srimad-Bhagavatam 4.29.Texts 29.1a-2a', 'sb/4/29/1a-2a'),
      ('sb', 'Srimad-Bhagavatam 4.29.Text 29.1b', 'sb/4/29/1b'),
      ('sb', 'Srimad-Bhagavatam 4.29.Text 29.2b', 'sb/4/29/2b'),
      ('cc', 'Caitanya-caritamrta Adi 1.1', 'cc/adi/1/1'),
      ('cc', 'Caitanya-caritamrta Madhya 1.1', 'cc/madhya/1/1'),
      ('cc', 'Caitanya-caritamrta Antya 20.1', 'cc/antya/20/1'),
      ('iso', 'Sri Isopanisad Invocation', 'iso/invocation'),
      ('iso', 'Sri Isopanisad Mantra 18', 'iso/18'),
      ('noi', 'Nectar of Instruction Text 11', 'noi/11'),
    ]) {
      final verse = DailyVerse.fromJson(response(day, scripture: scripture, reference: reference, path: path), day);
      expect(verse.reference, reference);
      expect(verse.scripture, scripture);
      expect(verse.translationUrl.toString(), 'https://vedabase.io/en/library/$path/');
      expect(verse.shareText, contains('Srila Prabhupada'));
    }
  });

  test('no unapproved translation or summary is displayed or shared', () {
    final source = response(day)
      ..['meaning'] = 'Unapproved summary'
      ..['translation'] = 'Unapproved translation'
      ..['sanskrit'] = 'Unverified text';
    final verse = DailyVerse.fromJson(source, day);
    expect(verse.shareText, isNot(contains('Unapproved')));
    expect(verse.shareText, isNot(contains('Unverified')));
    expect(verse.shareText, contains('https://vedabase.io/en/library/bg/4/34/'));
  });

  test('rejects stale dates, missing attribution, mismatched references and noncanonical URLs', () {
    for (final url in [
      'http://vedabase.io/en/library/bg/4/34/',
      'https://vedabase.io.evil.example/en/library/bg/4/34/',
      'https://vedabase.io@evil.example/en/library/bg/4/34/',
      'https://vedabase.io/en/library/bg/4/34/?other=1',
      'https://vedabase.io/en/library/bg/4/35/',
      'https://vedabase.io/en/library/bg/4/34/#summary',
    ]) {
      expect(() => DailyVerse.fromJson(response(day)..['translationUrl'] = url, day), throwsFormatException);
    }
    expect(() => DailyVerse.fromJson(response(day), '2026-12-25'), throwsFormatException);
    expect(() => DailyVerse.fromJson(response(day)..remove('source'), day), throwsFormatException);
    expect(() => DailyVerse.fromJson(response(day)..remove('translationAuthor'), day), throwsFormatException);
    expect(() => DailyVerse.fromJson(response(day)..['translationAuthor'] = 'Other author', day), throwsFormatException);
  });

  test('the later disciple-completed Bhagavatam is not accepted as Prabhupada-authored', () {
    for (final (reference, path) in [
      ('Srimad-Bhagavatam 10.13.65', 'sb/10/13/65'),
      ('Srimad-Bhagavatam 10.14.1', 'sb/10/14/1'),
      ('Srimad-Bhagavatam 11.1.1', 'sb/11/1/1'),
      ('Srimad-Bhagavatam 12.1.1', 'sb/12/1/1'),
    ]) {
      expect(() => DailyVerse.fromJson(response(day, scripture: 'sb', reference: reference, path: path), day), throwsFormatException);
    }
  });

  testWidgets('successful card displays the source reference and official translation link only', (tester) async {
    final today = dailyVerseLocalDay(DateTime.now());
    await tester.pumpWidget(ProviderScope(
      overrides: [dailyVerseProvider(today).overrideWith((ref) async =>
          DailyVerse.fromJson(response(today, scripture: 'noi', reference: 'Nectar of Instruction Text 11', path: 'noi/11')
            ..['meaning'] = 'Unapproved summary', today))],
      child: const MaterialApp(home: Scaffold(body: DailyVerseCard())),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Nectar of Instruction Text 11'), findsOneWidget);
    expect(find.text('Read Srila Prabhupada’s translation'), findsOneWidget);
    expect(find.text('Unapproved summary'), findsNothing);
    expect(find.text('Short meaning'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('unavailable source offers retry and the official library, not a summary', (tester) async {
    final today = dailyVerseLocalDay(DateTime.now());
    await tester.pumpWidget(ProviderScope(
      overrides: [dailyVerseProvider(today).overrideWith((ref) async => throw StateError('Unavailable'))],
      child: const MaterialApp(home: Scaffold(body: DailyVerseCard())),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Open Vedabase library'), findsOneWidget);
    expect(find.text('Short meaning'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
