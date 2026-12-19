import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/home/daily_verse_card.dart';

void main(){
  test('verse is stable within a civil date',(){
    expect(verseForDate(DateTime(2026,12,19,1)).reference,
      verseForDate(DateTime(2026,12,19,23)).reference);
  });
  test('each date advances to the next verse in the rotation',(){
    final start=DateTime.utc(2026,1,1);
    final seen=<String>{};
    for(var i=0;i<devotionalVerses.length;i++){
      seen.add(verseForDate(start.add(Duration(days:i))).reference);
    }
    expect(seen.length,devotionalVerses.length);
    expect(verseForDate(start.add(Duration(days:devotionalVerses.length))).reference,
      verseForDate(start).reference);
  });
}
