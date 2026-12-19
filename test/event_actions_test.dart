import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/data/models/event_model.dart';
import 'package:mobile_app/features/events/event_actions.dart';

void main(){
  test('calendar export escapes user text and excludes private links',(){
    final e=EventModel(
      id:'sample-event',templeId:'temple',groupId:'private-group',category:'kirtan',
      title:'Kirtan, class; welcome\nsecond line',eventMode:'hybrid',
      locationName:'Temple, Hall',meetingUrl:'https://example.org/private-meeting',
      description:'Internal meeting information',startsAt:DateTime.utc(2027,1,2,18),
      endsAt:DateTime.utc(2027,1,2,20),attendanceMode:'qr',isActive:true,
      createdAt:DateTime.utc(2026,12,19),updatedAt:DateTime.utc(2026,12,19),
    );
    final ics=eventCalendarText(e,stamp:DateTime.utc(2026,12,19));
    expect(ics,contains('DTSTART:20270102T180000Z'));
    expect(ics,contains('DTEND:20270102T200000Z'));
    expect(ics,contains(r'SUMMARY:Kirtan\, class\; welcome\nsecond line'));
    expect(ics,contains(r'LOCATION:Temple\, Hall'));
    expect(ics,isNot(contains('private-meeting')));
    expect(ics,isNot(contains('Internal meeting information')));
  });
  test('event JSON remains compatible with the existing backend',(){
    final e=EventModel.fromJson({
      'id':'event','templeId':'temple','category':'other','title':'Satsanga',
      'eventMode':'offline','startsAt':'2027-01-02T18:00:00Z','endsAt':'2027-01-02T20:00:00Z',
      'attendanceMode':'qr','isActive':true,'createdAt':'2026-12-19T00:00:00Z','updatedAt':'2026-12-19T00:00:00Z',
    });
    expect(e.featured,isFalse);
    expect(e.supportsRsvp,isFalse);
    expect(e.rsvpStatus,isNull);
  });
}
