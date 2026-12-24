import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/leadership/leadership_operations_models.dart';
void main(){
 test('care status uses due date and completion',(){
   final now=DateTime.utc(2026,12,24,10);
   expect(careStatus({'dueAt':'2026-12-24T09:00:00Z'},now),'Overdue');
   expect(careStatus({'dueAt':'2026-12-24T15:00:00Z'},now),'Due within 24 hours');
   expect(careStatus({'dueAt':'2026-12-27T15:00:00Z'},now),'Upcoming');
   expect(careStatus({'completedAt':'2026-12-24T09:00:00Z'},now),'Completed');
 });
 test('signed export keeps reported minutes and requires explicit row mapping',(){
   final payload=base64Url.encode(utf8.encode(jsonEncode({
     'version':1,'reportId':List.filled(24,'a').join(),'day':'2026-12-24','timezone':'Europe/London',
     'participants':[{'name':'Sample','minutes':45}],
   }))).replaceAll('=','');
   final signature=List.filled(64,'0').join();
   final report=SignedJapaExport.parse(jsonEncode({'payload':payload,'signature':signature}));
   expect(report.participants.single['minutes'],45);
   expect(report.request({0:'member'})['matches'],[{'index':0,'memberId':'member'}]);
   expect(report.request({})['matches'],isEmpty);
   expect(()=>SignedJapaExport.parse('{}'),throwsFormatException);
 });
 test('request id is suitable for idempotent retries',(){
   final id=operationRequestId();
   expect(RegExp(r'^[a-f0-9]{32}$').hasMatch(id),isTrue);
   expect(operationRequestId(),isNot(id));
 });
}
