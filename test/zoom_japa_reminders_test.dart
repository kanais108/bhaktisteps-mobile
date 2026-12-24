import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/notifications/zoom_japa_reminders.dart';
import 'package:mobile_app/data/models/event_model.dart';

void main() {
  final now = DateTime.utc(2026, 12, 24, 4);
  EventModel event(String id, DateTime start, {String? link = 'https://example.zoom.us/j/123456789?pwd=sample',
      String title = 'Daily Zoom Japa', bool active = true}) => EventModel(
    id: id, templeId: 'sample', groupId: 'private', title: title, category: 'other',
    eventMode: 'online', attendanceMode: 'manual', isActive: active, meetingUrl: link,
    startsAt: start, endsAt: start.add(const Duration(hours: 1)), createdAt: now, updatedAt: now,
  );

  test('accepts only HTTPS Zoom join URLs', () {
    expect(zoomJapaUri('https://zoom.us/j/123456789?pwd=sample'), isNotNull);
    expect(zoomJapaUri('https://example.zoom.us/my/dailyjapa'), isNotNull);
    for (final bad in [null, '', 'http://zoom.us/j/123', 'https://zoom.us.evil.test/j/123',
      'https://evilzoom.us/j/123', 'https://user@zoom.us/j/123', 'https://zoom.us:444/j/123',
      'https://zoom.us/profile', 'https://example.org/j/123']) {
      expect(zoomJapaUri(bad), isNull);
    }
  });

  test('selects active scheduled Japa sessions including ongoing ones', () {
    final ongoing = event('ongoing', now.subtract(const Duration(minutes: 20)));
    final future = event('next', now.add(const Duration(days: 1)), title: ' Daily   ZOOM Japa ');
    final events = [future, ongoing, event('cancelled', now, active: false),
      event('ended', now.subtract(const Duration(hours: 2))), event('other', now, title: 'Other Japa'),
      event('missing', now, link: null)];
    expect(upcomingZoomJapa(events, now).map((e) => e.id), ['ongoing', 'next']);
  });

  test('uses actual event times, deduplicates, and excludes past/out-of-window alerts', () {
    final next = now.add(const Duration(days: 1));
    final events = [event('next', next), event('duplicate', next),
      event('tooSoon', now.add(const Duration(minutes: 5))),
      event('later', now.add(const Duration(days: 15)))];
    expect(zoomJapaReminderTimes(events, now: now, leadMinutes: 10),
      [next.subtract(const Duration(minutes: 10))]);
    expect(() => zoomJapaReminderTimes(events, now: now, leadMinutes: 0), throwsArgumentError);
  });

  test('limits scheduled reminders', () {
    final events = List.generate(30, (i) => event('$i', now.add(Duration(hours: 2 + i))));
    expect(zoomJapaReminderTimes(events, now: now, leadMinutes: 15).length, zoomJapaReminderLimit);
  });
}
