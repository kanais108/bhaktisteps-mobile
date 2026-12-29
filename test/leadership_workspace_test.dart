import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/leadership/workspace.dart';
void main(){
 test('initiation checklist is available only to circle leaders',(){
  for(final role in ['DEVOTEE','SERVANT_LEADER','SECTOR_LEADER','SUPER_ADMIN']){
   expect(canUseWorkspace(role,WorkspaceTool.initiation),isFalse);
  }
  expect(canUseWorkspace('CIRCLE_LEADER',WorkspaceTool.initiation),isTrue);
 });
 test('module checklist and template editing have distinct role gates',(){
  for(final role in ['SERVANT_LEADER','SECTOR_LEADER','CIRCLE_LEADER']){
   expect(canUseWorkspace(role,WorkspaceTool.modules),isTrue);
   expect(canUseWorkspace(role,WorkspaceTool.templates),isFalse);
  }
  for(final role in ['SUPER_ADMIN','DEVOTEE','UNKNOWN']){
   expect(canUseWorkspace(role,WorkspaceTool.modules),isFalse);
  }
  expect(canUseWorkspace('SUPER_ADMIN',WorkspaceTool.templates),isTrue);
  expect(canUseWorkspace('DEVOTEE',WorkspaceTool.templates),isFalse);
  expect(canUseWorkspace('DEVOTEE',WorkspaceTool.directory),isFalse);
 });
 test('batch labels identify the responsible leader when available',(){
  expect(moduleBatchLabel({'name':'Group A','leader':{'fullName':'Facilitator A'}}),'Group A · Facilitator A');
  expect(moduleBatchLabel({'name':null,'group':{'name':'Group B'}}),'Group B');
  expect(moduleBatchLabel({'name':'Batch C'}),'Batch C');
 });
 test('member search and group filters are case insensitive and based on membership ids',(){
  final row=<String,dynamic>{'fullName':'Sample Devotee','email':'sample@example.com','phone':'12345','groupIds':['g1','g2']};
  expect(memberMatches(row,'SAMPLE'),isTrue);expect(memberMatches(row,'234'),isTrue);
  expect(memberMatches(row,'other'),isFalse);
  expect(inWorkspaceGroup(row,'g1'),isTrue);expect(inWorkspaceGroup(row,'g3'),isFalse);
  expect(inWorkspaceGroup(row,null),isTrue);
  expect(canFilterGroups('SERVANT_LEADER'),isFalse);expect(canFilterGroups('SECTOR_LEADER'),isTrue);
 });
}
