import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/notifications/sadhana_reminders.dart';
void main(){
 test('schedules future dates only and skips today when submitted',(){
  final now=DateTime(2026,12,29,10);
  final times=sadhanaReminderTimes(now,20,0,submittedDay:'2026-12-29');
  expect(times.length,13);expect(times.first,DateTime(2026,12,30,20));expect(times.last,DateTime(2027,1,11,20));
  expect(times.map(sadhanaReminderId).toSet().length,times.length);
 });
 test('never schedules a past time or silently accepts invalid time',(){
  final now=DateTime(2026,12,29,21);
  expect(sadhanaReminderTimes(now,20,0).first,DateTime(2026,12,30,20));
  expect(()=>sadhanaReminderTimes(now,24,0),throwsArgumentError);
  expect(sadhanaReminderId(now),inInclusiveRange(83000,83013));
 });
}
