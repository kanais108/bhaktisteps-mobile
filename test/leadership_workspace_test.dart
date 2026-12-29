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
  expect(canUseWorkspace('SERVANT_LEADER',WorkspaceTool.modules),isTrue);
  expect(canUseWorkspace('SERVANT_LEADER',WorkspaceTool.templates),isFalse);
  expect(canUseWorkspace('SUPER_ADMIN',WorkspaceTool.templates),isTrue);
  expect(canUseWorkspace('DEVOTEE',WorkspaceTool.directory),isFalse);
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
