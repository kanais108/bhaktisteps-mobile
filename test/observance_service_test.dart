import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/calendar/observance_service.dart';

void main() {
  test('parses local all-day observance and escaped folded description', () {
    final rows = parseObservances(
      'BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nDTSTART;VALUE=DATE:20261219\r\nSUMMARY:Festival, example\r\nDESCRIPTION:First\\nSecond\r\n line\r\nEND:VEVENT\r\nEND:VCALENDAR'
        .replaceAll('Festival,', r'Festival\,'),
      'Nagpur, India',
    );
    expect(rows.single.day, DateTime(2026,12,19));
    expect(rows.single.title,'Festival, example');
    expect(rows.single.description,'First\nSecondline');
    expect(rows.single.time,isEmpty);
    expect(rows.single.startsAt,isNull);
  });
  test('converts UTC timed event to chosen city including day rollover', () {
    final rows = parseObservances(
      'BEGIN:VCALENDAR\nBEGIN:VEVENT\nDTSTART:20261219T230000Z\nDTEND:20261220T003000Z\nSUMMARY:Example break fast\nEND:VEVENT\nEND:VCALENDAR',
      'Nagpur, India',
    );
    expect(rows.single.day,DateTime(2026,12,20));
    expect(rows.single.time,'04:30 – 06:00');
    expect(rows.single.startsAt!.isAtSameMomentAs(DateTime.utc(2026,12,19,23)),isTrue);
  });
  test('uses summer time in London', () {
    final rows = parseObservances(
      'BEGIN:VCALENDAR\nBEGIN:VEVENT\nDTSTART:20270601T060000Z\nDTEND:20270601T080000Z\nSUMMARY:Example break fast\nEND:VEVENT\nEND:VCALENDAR',
      'London, UK',
    );
    expect(rows.single.time,'07:00 – 09:00');
  });
  test('expanded locations have valid time zones', () {
    expect(calendarCities.length,greaterThan(50));
    for(final city in calendarCities.keys){expect(()=>calendarZone(city),returnsNormally);}
  });
  test('rejects non-calendar responses', () {
    expect(()=>parseObservances('<html>Unavailable</html>','London, UK'),throwsFormatException);
  });
}
