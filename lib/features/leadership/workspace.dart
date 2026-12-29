import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/devotional_loading_card.dart';
import '../../core/widgets/devotional_motion.dart';
import '../../data/models/user_model.dart';
import '../../data/services/api_service.dart';
import '../members/member_sadhana_detail_screen.dart';
import '../users/user_session_provider.dart';
import 'leadership_models.dart';
import 'leadership_operations_models.dart';

enum WorkspaceTool {
  directory('Member search', Icons.person_search_outlined),
  modules('Module checklists', Icons.checklist_rounded),
  initiation('Initiation checklist', Icons.assignment_turned_in_outlined),
  templates('Manage module templates', Icons.playlist_add_check),
  meetings('Team meetings', Icons.groups_rounded),
  reminders('Sadhana reminders', Icons.notifications_active_outlined);
  const WorkspaceTool(this.title,this.icon);
  final String title;
  final IconData icon;
}
bool canUseWorkspace(String role,WorkspaceTool tool)=>switch(tool){
  WorkspaceTool.directory||WorkspaceTool.reminders=>['SERVANT_LEADER','SECTOR_LEADER','CIRCLE_LEADER','SUPER_ADMIN'].contains(role),
  WorkspaceTool.modules=>['SERVANT_LEADER','SECTOR_LEADER','CIRCLE_LEADER'].contains(role),
  WorkspaceTool.initiation=>role=='CIRCLE_LEADER',
  WorkspaceTool.templates=>role=='SUPER_ADMIN',
  WorkspaceTool.meetings=>['SERVANT_LEADER','SECTOR_LEADER','CIRCLE_LEADER'].contains(role),
};
bool canFilterGroups(String role)=>['SECTOR_LEADER','CIRCLE_LEADER','SUPER_ADMIN'].contains(role);
typedef WorkspaceRequest=({String actorId,String resource});
final workspaceProvider=FutureProvider.autoDispose.family<Object?,WorkspaceRequest>((ref,request)async{
  final actor=ref.watch(selectedUserProvider);
  if(actor==null||!actor.isLeader||actor.id!=request.actorId)throw StateError('Leadership access required');
  final token=CancelToken();
  ref.onDispose(()=>token.cancel());
  final result=await ref.read(apiServiceProvider).dio.get('/leadership/workspace/'+request.resource,cancelToken:token);
  return result.data;
},retry:(_,__)=>null);

String idOf(OperationRow row)=>row['id'].toString();
String nameOf(OperationRow row)=>row['fullName'].toString();
String moduleBatchLabel(OperationRow row){
 final name=(row['name']??(row['group'] as Map?)?['name']??'Assigned batch').toString();
 final leader=(row['leader'] as Map?)?['fullName']?.toString().trim()??'';
 return leader.isEmpty?name:name+' · '+leader;
}
bool memberMatches(OperationRow row,String query)=>['fullName','email','phone'].any((field)=>(row[field]?.toString()??'').toLowerCase().contains(query.trim().toLowerCase()));
List<OperationRow> directoryMembers(Object? data)=>operationRows((data as Map)['members']);
List<OperationRow> directoryGroups(Object? data)=>operationRows((data as Map)['groups']);
bool inWorkspaceGroup(OperationRow row,String? group)=>group==null||(row['groupIds'] is List&&(row['groupIds'] as List).contains(group));

Widget workspaceLink(BuildContext context,WorkspaceTool tool,String subtitle)=>Card(child:ListTile(
  leading:Icon(tool.icon,color:context.palette.primary),
  title:Text(tool.title,style:const TextStyle(fontWeight:FontWeight.w700)),
  subtitle:Text(subtitle),trailing:const Icon(Icons.chevron_right_rounded),
  onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>WorkspaceScreen(tool:tool))),
));
class MemberSearchHomeLink extends ConsumerWidget{
 const MemberSearchHomeLink({super.key});
 @override Widget build(BuildContext context,WidgetRef ref){
   final actor=ref.watch(selectedUserProvider);
   if(actor==null||!actor.isLeader)return const SizedBox.shrink();
   return workspaceLink(context,WorkspaceTool.directory,'Find devotees within your authorised scope');
 }
}
class WorkspaceLinks extends ConsumerWidget{
 const WorkspaceLinks({super.key});
 @override Widget build(BuildContext context,WidgetRef ref){
  final actor=ref.watch(selectedUserProvider);
  if(actor==null)return const SizedBox.shrink();
  const descriptions={
   WorkspaceTool.directory:'Search by name, email or phone; filter by Bhakti Steps group',
   WorkspaceTool.modules:'Complete per-member module checklists',
   WorkspaceTool.initiation:'Private candidate review and PDF/Excel export',
   WorkspaceTool.templates:'Create module templates and append questions without a new app build',
   WorkspaceTool.meetings:'Schedule, record attendance, minutes and action items',
   WorkspaceTool.reminders:'Remind selected devotees who have not submitted today',
  };
  return Column(children:[for(final tool in WorkspaceTool.values)if(canUseWorkspace(actor.role,tool))workspaceLink(context,tool,descriptions[tool]!)]);
 }
}

class WorkspaceScreen extends ConsumerStatefulWidget{
 const WorkspaceScreen({super.key,required this.tool});
 final WorkspaceTool tool;
 @override ConsumerState<WorkspaceScreen> createState()=>_WorkspaceScreenState();
}
class _WorkspaceScreenState extends ConsumerState<WorkspaceScreen>{
 late final String? owner;
 String search='';
 String? group,batchId,templateId,memberId;
 bool busy=false;
 String itemType='yesno';
 final title=TextEditingController(),section=TextEditingController(),question=TextEditingController(),agenda=TextEditingController();
 final draftItems=<OperationRow>[];
 final selected=<String>{};
 DateTime? meetingTime;
 @override void initState(){super.initState();owner=ref.read(selectedUserProvider)?.id;}
 @override void dispose(){title.dispose();section.dispose();question.dispose();agenda.dispose();super.dispose();}
 bool get authorised{
  if(!mounted)return false;
  final a=ref.read(selectedUserProvider);return a!=null&&a.id==owner&&canUseWorkspace(a.role,widget.tool);
 }
 WorkspaceRequest request(String resource)=>(actorId:owner!,resource:resource);
 void refresh(String resource){if(authorised)ref.invalidate(workspaceProvider(request(resource)));}
 void notice(String value){if(authorised)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(value)));}
 Future<void> work(Future<void> Function(Dio api) action)async{
  if(busy||!authorised)return;
  setState(()=>busy=true);
  try{await action(ref.read(apiServiceProvider).dio);}
  catch(e){notice(e is DioException&&e.response?.statusCode==409?'Data changed. Refresh before saving again.':'Unable to complete the request. Check permissions or connection.');}
  finally{if(mounted)setState(()=>busy=false);}
 }
 Future<bool> confirm(String title,String message,String button)async{
  if(!authorised)return false;
  final result=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(title),content:Text(message),actions:[
   TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
   FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(button)),
  ]));
  return result==true&&authorised;
 }
 Widget load(String resource,Widget Function(Object? data) buildData){
  return ref.watch(workspaceProvider(request(resource))).when(
   skipLoadingOnRefresh:false,skipLoadingOnReload:false,
   loading:()=>const DevotionalLoadingCard(label:'Loading authorised information…'),
   error:(_,__)=>Card(child:ListTile(title:const Text('Unable to load information'),
    subtitle:const Text('Check your access or connection. The new backend must be deployed.'),
    trailing:IconButton(icon:const Icon(Icons.refresh),tooltip:'Retry',onPressed:()=>refresh(resource)))),
   data:(data){try{return buildData(data);}catch(_){return const Padding(padding:EdgeInsets.all(16),child:Text('Unexpected response. Refresh and try again.'));}},
  );
 }
 Widget h(String value)=>Padding(padding:const EdgeInsets.only(top:18,bottom:8),child:Text(value,style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)));
 Widget button(String label,VoidCallback? onTap)=>Padding(padding:const EdgeInsets.symmetric(vertical:10),
  child:SizedBox(width:double.infinity,child:FilledButton(onPressed:busy?null:onTap,child:Text(label))));
 Widget searchBox(String label)=>TextFormField(initialValue:search,onChanged:(s)=>setState(()=>search=s),decoration:InputDecoration(labelText:label,prefixIcon:const Icon(Icons.search)));
 Widget chooser(List<OperationRow> rows,String? value,ValueChanged<String?> change,{required String label,required String Function(OperationRow) text}){
  return DropdownButtonFormField<String>(key:ValueKey(label+':'+(value??'')),initialValue:rows.any((r)=>idOf(r)==value)?value:null,
   isExpanded:true,decoration:InputDecoration(labelText:label),
   items:rows.map((r)=>DropdownMenuItem<String>(value:idOf(r),child:Text(text(r),overflow:TextOverflow.ellipsis))).toList(),
   onChanged:busy?null:change);
 }
 Widget groupChooser(List<OperationRow> groups){
  final rows=<OperationRow>[{'id':'all','name':'All Bhakti Steps groups / unassigned'},...groups];
  return chooser(rows,group??'all',(v)=>setState((){group=v=='all'?null:v;selected.clear();}),label:'Bhakti Steps group',text:(r)=>r['name'].toString());
 }
 String stamp(Object? value){
  final d=DateTime.tryParse(value?.toString()??'');
  return d==null?'Not recorded':DateFormat('d MMM yyyy, h:mm a').format(d.toLocal());
 }
 @override Widget build(BuildContext context){
  final actor=ref.watch(selectedUserProvider);
  if(actor==null||actor.id!=owner||!canUseWorkspace(actor.role,widget.tool))return Scaffold(appBar:AppBar(title:Text(widget.tool.title)),body:const Center(child:Text('Authorised leadership account required.')));
  return Scaffold(backgroundColor:context.palette.background,appBar:AppBar(title:Text(widget.tool.title),actions:[
   IconButton(tooltip:'Refresh',icon:const Icon(Icons.refresh),onPressed:busy?null:(){
    for(final resource in ['directory','batches','templates?kind=module','templates?kind=initiation','initiation-members','team','meetings',pendingResource]){refresh(resource);}
   }),
  ]),body:SafeArea(top:false,child:ListView(padding:const EdgeInsets.fromLTRB(16,8,16,24),children:[
   if(busy)const LinearProgressIndicator(),
   DevotionalReveal(child:switch(widget.tool){
    WorkspaceTool.directory=>directoryPanel(actor.role),
    WorkspaceTool.modules=>modulePanel(),
    WorkspaceTool.initiation=>initiationPanel(),
    WorkspaceTool.templates=>templatePanel(),
    WorkspaceTool.meetings=>meetingPanel(),
    WorkspaceTool.reminders=>reminderPanel(actor.role),
   }),
  ])));
 }
 Widget directoryPanel(String role)=>load('directory',(data){
  final groups=directoryGroups(data),members=directoryMembers(data).where((r)=>memberMatches(r,search)&&inWorkspaceGroup(r,group)).toList();
  final groupNames={for(final row in groups)idOf(row):row['name'].toString()};
  return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   const Text('Search active devotees in your authorised leadership scope.'),
   const SizedBox(height:12),searchBox('Name, email or phone'),
   if(canFilterGroups(role))...[const SizedBox(height:12),groupChooser(groups)],
   h(members.length.toString()+' matching devotees'),
   if(members.isEmpty)const Text('No matching devotees.'),
   for(final member in members)Card(child:ListTile(
    leading:CircleAvatar(backgroundColor:context.palette.primarySoft,child:Icon(Icons.person_outline,color:context.palette.primary)),
    title:Text(nameOf(member),style:const TextStyle(fontWeight:FontWeight.w700)),
    subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     if((member['email']??'').toString().isNotEmpty)Text(member['email'].toString()),
     if((member['phone']??'').toString().isNotEmpty)Text(member['phone'].toString()),
     if(member['groupIds'] is List)Text((member['groupIds'] as List).map((g)=>groupNames[g]).whereType<String>().join(' · ')),
    ]),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>MemberSadhanaDetailScreen(member:UserModel.fromJson(member)))))),
  ]);
 });
 Widget modulePanel()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  const Text('Select a Bhakti Steps batch within your leadership scope, then choose the module and devotee. All authorised leaders use the same saved checklist. New questions are loaded from the server.'),
  h('Choose batch and devotee'),
  load('batches',(data){
   final batches=operationRows(data);
   if(batches.isEmpty)return const Text('No active Bhakti Steps batches in your leadership scope.');
   final batch=batches.where((b)=>idOf(b)==batchId).firstOrNull;
   final members=batch==null?<OperationRow>[]:operationRows(batch['members']).map((r)=>Map<String,dynamic>.from(r['user'] as Map)).toList();
   return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    chooser(batches,batchId,(v)=>setState((){batchId=v;memberId=null;}),label:'Bhakti Steps batch',text:moduleBatchLabel),
    if(batch!=null)...[const SizedBox(height:12),chooser(members,memberId,(v)=>setState(()=>memberId=v),label:'Member',text:nameOf)],
   ]);
  }),
  h('Module'),
  load('templates?kind=module',(data){
   final templates=operationRows(data);
   if(templates.isEmpty)return const Text('No approved module templates yet. Ask the template administrator to add them.');
   return Column(children:[
    chooser(templates,templateId,(v)=>setState(()=>templateId=v),label:'Module checklist',text:(r)=>r['title'].toString()),
    button('Open member checklist',batchId==null||memberId==null||templateId==null?null:()=>openChecklist(false)),
   ]);
  }),
 ]);
 Widget initiationPanel()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  Card(color:context.palette.primarySoft,child:const Padding(padding:EdgeInsets.all(16),child:Text('Confidential · Circle Leader only. This is a candidate review record, not automatic initiation approval.'))),
  h('Select candidate'),
  load('initiation-members',(data){
   final members=operationRows(data);
   if(members.isEmpty)return const Text('No active devotees in your assigned care scope.');
   return chooser(members,memberId,(v)=>setState(()=>memberId=v),label:'Candidate',text:nameOf);
  }),
  load('templates?kind=initiation',(data){
   final templates=operationRows(data);
   if(templates.isEmpty)return const Text('Initiation template has not been configured.');
   final t=templates.first;
   return Column(children:[
    h(t['title'].toString()),
    Text(operationRows(t['items']).length.toString()+' response fields'),
    button('Open initiation checklist',memberId==null?null:()=>openChecklist(true,idOf(t))),
   ]);
  }),
 ]);
 void openChecklist(bool initiation,[String? specific]){
  final t=specific??templateId;
  if(!authorised||t==null||memberId==null)return;
  Navigator.push(context,MaterialPageRoute(builder:(_)=>ChecklistEditor(templateId:t,memberId:memberId!,batchId:initiation?null:batchId,initiation:initiation)));
 }
 Widget templatePanel()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  const Text('Template administrator only. Add official module titles and items. App users see new items after refreshing; existing answers are preserved.'),
  h('Create or append to template'),
  load('templates?kind=module',(data){
   final templates=operationRows(data),rows=<OperationRow>[{'id':'new','title':'Create a new module'},...templates];
   final current=templates.where((r)=>idOf(r)==templateId).firstOrNull;
   return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    chooser(rows,templateId??'new',(v)=>setState((){templateId=v=='new'?null:v;draftItems.clear();}),label:'Module template',text:(r)=>r['title'].toString()),
    if(current==null)TextField(controller:title,maxLength:150,enabled:!busy,decoration:const InputDecoration(labelText:'Official module title')),
    if(current!=null)Text(operationRows(current['items']).length.toString()+' existing items. New items will be appended.'),
    const SizedBox(height:12),TextField(controller:section,maxLength:150,enabled:!busy,decoration:const InputDecoration(labelText:'Section')),
    TextField(controller:question,maxLength:300,enabled:!busy,maxLines:2,decoration:const InputDecoration(labelText:'Checklist question')),
    DropdownButtonFormField<String>(initialValue:itemType,decoration:const InputDecoration(labelText:'Response type'),items:[
      for(final t in const {'yesno':'Yes / No / Not applicable','text':'Short text','multiline':'Long text','date':'Date'}.entries)DropdownMenuItem(value:t.key,child:Text(t.value)),
    ],onChanged:busy?null:(v){if(v!=null)setState(()=>itemType=v);}),
    OutlinedButton.icon(icon:const Icon(Icons.add),label:const Text('Add question'),onPressed:busy?null:(){
     if(section.text.trim().isEmpty||question.text.trim().isEmpty){notice('Enter section and question.');return;}
     if(draftItems.length>=150){notice('Maximum 150 items.');return;}
     setState(()=>draftItems.add({'section':section.text.trim(),'label':question.text.trim(),'type':itemType}));question.clear();
    }),
    for(var i=0;i<draftItems.length;i++)ListTile(title:Text(draftItems[i]['label'].toString()),subtitle:Text(draftItems[i]['section'].toString()+' · '+draftItems[i]['type'].toString()),trailing:IconButton(icon:const Icon(Icons.remove_circle_outline),tooltip:'Remove draft item',onPressed:busy?null:()=>setState(()=>draftItems.removeAt(i)))),
    button(current==null?'Create module template':'Append questions',draftItems.isEmpty?null:()async{
     if(current==null&&title.text.trim().isEmpty){notice('Enter the official module title.');return;}
     if(!await confirm('Save template?','Publish '+draftItems.length.toString()+' checklist questions to authorised leaders.','Save'))return;
     await work((api)async{
      if(current==null){await api.post('/leadership/workspace/templates',data:{'title':title.text.trim(),'items':draftItems});}
      else{await api.patch('/leadership/workspace/templates/'+idOf(current)+'/items',data:{'templateRevision':current['revision'],'items':draftItems});}
      if(!authorised)return;setState(()=>draftItems.clear());title.clear();refresh('templates?kind=module');notice('Module template saved.');
     });
    }),
   ]);
  }),
 ]);
 Future<void> chooseMeetingTime()async{
  final now=DateTime.now();
  final d=await showDatePicker(context:context,initialDate:now,firstDate:now,lastDate:now.add(const Duration(days:365)));
  if(d==null||!authorised)return;
  final t=await showTimePicker(context:context,initialTime:TimeOfDay.now());
  if(t==null||!authorised)return;
  final result=DateTime(d.year,d.month,d.day,t.hour,t.minute);
  if(!result.isAfter(now)){notice('Choose a future meeting.');return;}
  setState(()=>meetingTime=result);
 }
 Widget participants(List<OperationRow> rows,{int max=100}){
  final allowed=rows.map(idOf).toSet(),visible=rows.where((r)=>memberMatches(r,search)).toList();
  return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   searchBox('Find a participant'),
   Text(selected.where(allowed.contains).length.toString()+' selected'),
   for(final r in visible)CheckboxListTile(contentPadding:EdgeInsets.zero,title:Text(nameOf(r)),subtitle:r['role']==null?null:Text(r['role'].toString().replaceAll('_',' ')),value:selected.contains(idOf(r)),onChanged:busy?null:(checked)=>setState((){
    final id=idOf(r);if(checked==true&&selected.length<max)selected.add(id);else if(checked==false)selected.remove(id);
   })),
  ]);
 }
 Widget meetingPanel()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  const Text('Schedule meetings with your assigned team. Record attendance and private meeting minutes/action items. Invited leaders can view the meeting details.'),
  h('Schedule a team meeting'),
  TextField(controller:title,maxLength:150,enabled:!busy,decoration:const InputDecoration(labelText:'Meeting title')),
  TextField(controller:agenda,maxLength:2000,maxLines:3,enabled:!busy,decoration:const InputDecoration(labelText:'Agenda')),
  OutlinedButton.icon(icon:const Icon(Icons.calendar_month),label:Text(meetingTime==null?'Choose date and time':stamp(meetingTime!.toIso8601String())),onPressed:busy?null:chooseMeetingTime),
  h('Participants'),
  load('team',(data){
   final rows=operationRows(data);
   final available=rows.map(idOf).toSet();
   return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    participants(rows),
    if(rows.isEmpty)const Text('No currently assigned team members.'),
    button('Schedule meeting',meetingTime==null||selected.isEmpty?null:()async{
     final ids=selected.where(available.contains).toList();
     if(ids.isEmpty||title.text.trim().isEmpty){notice('Enter title, meeting time and participants.');return;}
     if(!await confirm('Schedule meeting?','Create a meeting for '+ids.length.toString()+' selected participants.','Schedule'))return;
     await work((api)async{
      await api.post('/leadership/workspace/meetings',data:{'title':title.text.trim(),'agenda':agenda.text.trim(),'scheduledAt':meetingTime!.toUtc().toIso8601String(),'memberIds':ids});
      if(!authorised)return;setState((){meetingTime=null;selected.clear();});title.clear();agenda.clear();refresh('meetings');notice('Team meeting scheduled.');
     });
    }),
   ]);
  }),
  h('Team meetings'),
  load('meetings',(data){
   final rows=operationRows(data);
   return Column(children:[
    if(rows.isEmpty)const Text('No team meetings yet.'),
    for(final row in rows)Card(child:ListTile(title:Text(row['title'].toString()),subtitle:Text(stamp(row['scheduledAt'])+' · '+row['status'].toString()+'\n'+row['owner']['fullName'].toString()),trailing:const Icon(Icons.chevron_right),onTap:busy?null:()async{
     await Navigator.push(context,MaterialPageRoute(builder:(_)=>TeamMeetingDetail(meeting:row)));
     if(authorised)refresh('meetings');
    })),
   ]);
  }),
 ]);
 String get pendingResource=>'pending-sadhana?'+Uri(queryParameters:{'day':leadershipDay(DateTime.now()),if(group!=null)'groupId':group}).query;
 Widget reminderPanel(String role)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  const Text('Gently remind devotees who have not recorded today’s Sadhana. The server rechecks submissions and sends an inbox message and optional push alert. One confirmed reminder action per leader per day.'),
  if(canFilterGroups(role))load('directory',(data)=>groupChooser(directoryGroups(data))),
  h('Today’s pending entries'),
  load(pendingResource,(data){
   final rows=operationRows(data),available=rows.map(idOf).toSet();
   return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    if(rows.isEmpty)const Text('No pending entries in the selected scope.'),
    if(rows.isNotEmpty)...[
     participants(rows,max:200),
     TextButton(onPressed:busy?null:()=>setState((){selected.clear();selected.addAll(rows.take(200).map(idOf));}),child:const Text('Select all pending (up to 200)')),
     button('Review reminder',selected.isEmpty?null:()async{
      final ids=selected.where(available.contains).toList();
      if(ids.isEmpty)return;
      if(!await confirm('Send Sadhana reminder?','Send a gentle reminder to '+ids.length.toString()+' selected devotees who still have no entry. This is limited to one confirmed action today.','Send reminder'))return;
      await work((api)async{
       final r=await api.post('/leadership/workspace/sadhana-reminder',data:{'day':leadershipDay(DateTime.now()),if(group!=null)'groupId':group,'memberIds':ids});
       if(!authorised)return;
       final result=r.data as Map;
       setState(()=>selected.clear());refresh(pendingResource);
       notice(result['duplicate']==true?'A reminder was already sent today.':'Reminder inbox recipients: '+result['recipients'].toString()+'. Push: '+result['pushStatus'].toString()+'.');
      });
     }),
    ],
   ]);
  }),
 ]);
}

class ChecklistEditor extends ConsumerStatefulWidget{
 const ChecklistEditor({super.key,required this.templateId,required this.memberId,required this.initiation,this.batchId});
 final String templateId,memberId;
 final String? batchId;
 final bool initiation;
 @override ConsumerState<ChecklistEditor> createState()=>_ChecklistEditorState();
}
class _ChecklistEditorState extends ConsumerState<ChecklistEditor>{
 late final String? owner;
 final answers=<String,String>{};
 OperationRow? model;
 bool busy=false,loading=true,dirty=false,failed=false;
 String get endpoint=>'/leadership/workspace/checklists/'+widget.templateId+'/'+widget.memberId;
 bool get authorised{
  if(!mounted)return false;
  final a=ref.read(selectedUserProvider);return a!=null&&a.id==owner&&canUseWorkspace(a.role,widget.initiation?WorkspaceTool.initiation:WorkspaceTool.modules);
 }
 @override void initState(){super.initState();owner=ref.read(selectedUserProvider)?.id;WidgetsBinding.instance.addPostFrameCallback((_){if(authorised)reload();});}
 void notice(String text){if(authorised)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
 void accept(Object? data){
  final row=Map<String,dynamic>.from(data as Map),items=operationRows(row['items']),raw=Map<String,dynamic>.from(row['answers'] as Map);
  setState((){
   model=row;answers.clear();
   for(final item in items){final key=item['key'].toString(),value=raw[key];if(value is String)answers[key]=value;}
   loading=false;failed=false;dirty=false;
  });
 }
 Future<void> reload()async{
  if(!authorised||busy)return;
  setState((){loading=true;failed=false;model=null;answers.clear();});
  try{final response=await ref.read(apiServiceProvider).dio.get(endpoint,queryParameters:{if(widget.batchId!=null)'batchId':widget.batchId});
    if(authorised)accept(response.data);
  }catch(_){if(authorised)setState((){loading=false;failed=true;});}
 }
 Future<void> save()async{
  if(!authorised||busy||model==null)return;
  setState(()=>busy=true);
  try{
   final response=await ref.read(apiServiceProvider).dio.post(endpoint,data:{'templateRevision':model!['templateRevision'],'recordRevision':model!['recordRevision'],'answers':Map<String,String>.from(answers),if(widget.batchId!=null)'batchId':widget.batchId});
   if(authorised){accept(response.data);notice('Checklist saved.');}
  }catch(e){notice(e is DioException&&e.response?.statusCode==409?'Checklist changed elsewhere. Refresh before editing again.':'Unable to save checklist. Check your access and connection.');}
  finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> export(String format)async{
  if(!authorised||busy||dirty||model==null||(model!['recordRevision'] as num)<=0)return;
  setState(()=>busy=true);
  try{
   final r=await ref.read(apiServiceProvider).dio.get<List<int>>(endpoint+'/export',queryParameters:{'format':format,if(widget.batchId!=null)'batchId':widget.batchId},options:Options(responseType:ResponseType.bytes,receiveTimeout:const Duration(seconds:60)));
   if(!authorised)return;
   final bytes=r.data;if(bytes==null||bytes.isEmpty)throw const FormatException('Empty file');
   final dir=await getTemporaryDirectory();
   final file=File(dir.path+'/checklist-'+operationRequestId()+'.'+format);
   await file.writeAsBytes(bytes,flush:true);
   if(!authorised){await file.delete();return;}
   final result=await OpenFilex.open(file.path);
   notice(result.type==ResultType.done?'Confidential checklist exported.':'Checklist downloaded, but no viewer could open it.');
  }catch(_){notice(format=='pdf'?'Unable to export PDF. For other scripts or special characters, use Excel.':'Unable to export Excel.');}
  finally{if(mounted)setState(()=>busy=false);}
 }
 void change(String key,String? value){setState((){if(value==null||value.isEmpty)answers.remove(key);else answers[key]=value;dirty=true;});}
 Widget input(OperationRow item){
  final key=item['key'].toString(),label=item['label'].toString(),type=item['type'].toString(),value=answers[key];
  return Padding(padding:const EdgeInsets.only(bottom:12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Text(label,style:const TextStyle(fontWeight:FontWeight.w600)),
   const SizedBox(height:5),
   if(type=='yesno')Wrap(spacing:6,runSpacing:5,children:[for(final option in ['Yes','No','Not applicable','Not recorded'])ChoiceChip(
    label:Text(option),selected:option=='Not recorded'?value==null||value.isEmpty:value==option,
    onSelected:busy?null:(_)=>change(key,option=='Not recorded'?null:option),
   )])
   else if(type=='date')Row(children:[
    Expanded(child:OutlinedButton.icon(icon:const Icon(Icons.calendar_month),label:Text(value??'Choose date'),onPressed:busy?null:()async{
     final d=await showDatePicker(context:context,initialDate:DateTime.tryParse(value??'')??DateTime.now(),firstDate:DateTime(1900),lastDate:DateTime.now().add(const Duration(days:365)));
     if(d!=null&&authorised)change(key,leadershipDay(d));
    })),
    if(value!=null)IconButton(tooltip:'Clear date',onPressed:busy?null:()=>change(key,null),icon:const Icon(Icons.clear)),
   ])
   else TextFormField(key:ValueKey(key+':'+model!['recordRevision'].toString()),initialValue:value??'',enabled:!busy,
    maxLength:type=='multiline'?3000:500,maxLines:type=='multiline'?4:1,onChanged:(v)=>change(key,v),decoration:const InputDecoration(hintText:'Not recorded',counterText:'')),
  ]));
 }
 @override Widget build(BuildContext context){
  final actor=ref.watch(selectedUserProvider);
  if(actor==null||actor.id!=owner||!canUseWorkspace(actor.role,widget.initiation?WorkspaceTool.initiation:WorkspaceTool.modules))return Scaffold(appBar:AppBar(title:const Text('Checklist')),body:const Center(child:Text('Access required.')));
  final data=model;
  final items=data==null?<OperationRow>[]:operationRows(data['items']);
  final groups=<String,List<OperationRow>>{};
  for(final item in items){groups.putIfAbsent(item['section'].toString(),()=>[]).add(item);}
  final count=items.where((i)=>(answers[i['key'].toString()]??'').trim().isNotEmpty).length;
  return Scaffold(backgroundColor:context.palette.background,appBar:AppBar(title:Text(widget.initiation?'Initiation checklist':'Module checklist'),actions:[
   IconButton(tooltip:'Refresh checklist',icon:const Icon(Icons.refresh),onPressed:busy?null:()async{
    if(dirty){final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Discard unsaved changes?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Reload'))]));if(ok!=true||!authorised)return;}
    await reload();
   }),
  ]),body:SafeArea(top:false,child:loading?const Center(child:CircularProgressIndicator()):failed||data==null?Center(child:TextButton.icon(onPressed:reload,icon:const Icon(Icons.refresh),label:const Text('Unable to load · Retry'))):
   ListView(padding:const EdgeInsets.all(16),children:[
    Text(data['title'].toString(),style:Theme.of(context).textTheme.headlineSmall),
    Text(data['member']['fullName'].toString(),style:const TextStyle(fontWeight:FontWeight.w700)),
    const SizedBox(height:8),
    Text(count.toString()+' / '+items.length.toString()+' questions recorded'+(dirty?' · Unsaved changes':'')),
    LinearProgressIndicator(value:items.isEmpty?0:count/items.length),
    if(widget.initiation)const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('Confidential. Unanswered items remain unrecorded. No automatic initiation approval.')),
    if(busy)const LinearProgressIndicator(),
    for(final entry in groups.entries)Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     Text(entry.key,style:TextStyle(color:context.palette.primary,fontWeight:FontWeight.w800,fontSize:17)),const SizedBox(height:14),
     for(final item in entry.value)input(item),
    ]))),
    FilledButton.icon(icon:const Icon(Icons.save_outlined),label:const Text('Save checklist'),onPressed:busy?null:save),
    if((data['recordRevision'] as num)>0)...[
     OutlinedButton.icon(icon:const Icon(Icons.picture_as_pdf_outlined),label:const Text('Export saved PDF'),onPressed:busy||dirty?null:()=>export('pdf')),
     OutlinedButton.icon(icon:const Icon(Icons.table_chart_outlined),label:const Text('Export saved Excel'),onPressed:busy||dirty?null:()=>export('xlsx')),
     const Text('Exports contain saved responses. Excel preserves all scripts; PDF supports English/Latin text. Keep files confidential.'),
    ],
   ])));
 }
}

class TeamMeetingDetail extends ConsumerStatefulWidget{
 const TeamMeetingDetail({super.key,required this.meeting});
 final OperationRow meeting;
 @override ConsumerState<TeamMeetingDetail> createState()=>_TeamMeetingDetailState();
}
class _TeamMeetingDetailState extends ConsumerState<TeamMeetingDetail>{
 late final String? owner;
 late final TextEditingController minutes,actions;
 late String status;
 final attendance=<String,String>{};
 bool busy=false;
 @override void initState(){
  super.initState();owner=ref.read(selectedUserProvider)?.id;
  minutes=TextEditingController(text:widget.meeting['minutes']?.toString()??'');
  actions=TextEditingController(text:widget.meeting['actions']?.toString()??'');
  status=widget.meeting['status'].toString();
  for(final row in operationRows(widget.meeting['attendees']))if(row['attendance'] is String)attendance[row['userId'].toString()]=row['attendance'].toString();
 }
 @override void dispose(){minutes.dispose();actions.dispose();super.dispose();}
 bool get authorised{
  if(!mounted)return false;final a=ref.read(selectedUserProvider);return a!=null&&a.id==owner&&canUseWorkspace(a.role,WorkspaceTool.meetings);
 }
 Future<void> save()async{
  if(!authorised||busy||widget.meeting['canEdit']!=true)return;
  setState(()=>busy=true);
  try{
   await ref.read(apiServiceProvider).dio.patch('/leadership/workspace/meetings/'+idOf(widget.meeting),data:{'status':status,'minutes':minutes.text,'actions':actions.text,'attendance':attendance});
   if(authorised){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Meeting saved.')));Navigator.pop(context);}
  }catch(_){if(authorised)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Unable to save. Refresh and check your access.')));}
  finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context){
  final a=ref.watch(selectedUserProvider);
  if(a==null||a.id!=owner||!canUseWorkspace(a.role,WorkspaceTool.meetings))return Scaffold(appBar:AppBar(title:const Text('Team meeting')),body:const Center(child:Text('Access required.')));
  final row=widget.meeting,editable=row['canEdit']==true,participants=operationRows(row['attendees']);
  return Scaffold(appBar:AppBar(title:const Text('Team meeting')),body:ListView(padding:const EdgeInsets.all(16),children:[
   Text(row['title'].toString(),style:Theme.of(context).textTheme.headlineSmall),
   Text(DateFormat('d MMM yyyy, h:mm a').format(DateTime.parse(row['scheduledAt'].toString()).toLocal())),
   Text('Organiser: '+row['owner']['fullName'].toString()),
   const SizedBox(height:12),const Text('Agenda',style:TextStyle(fontWeight:FontWeight.w700)),Text(row['agenda'].toString()),
   const SizedBox(height:12),Text('Status: '+status),
   if(editable)Wrap(spacing:8,children:[for(final s in ['scheduled','completed','cancelled'])ChoiceChip(label:Text(s),selected:status==s,onSelected:busy?null:(_)=>setState(()=>status=s))]),
   const SizedBox(height:12),const Text('Participants',style:TextStyle(fontWeight:FontWeight.w700)),
   for(final p in participants)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(p['user']['fullName'].toString(),style:const TextStyle(fontWeight:FontWeight.w700)),
    if(editable)Wrap(spacing:6,children:[for(final s in ['present','absent','excused'])ChoiceChip(label:Text(s),selected:attendance[p['userId']]==s,onSelected:busy?null:(_)=>setState(()=>attendance[p['userId'].toString()]=s))])
    else Text(attendance[p['userId']]??'Not recorded'),
   ]))),
   if(editable)...[
    const SizedBox(height:12),TextField(controller:minutes,enabled:!busy,maxLength:4000,maxLines:5,decoration:const InputDecoration(labelText:'Meeting minutes (organiser only)')),
    TextField(controller:actions,enabled:!busy,maxLength:4000,maxLines:4,decoration:const InputDecoration(labelText:'Action items (organiser only)')),
    FilledButton.icon(icon:const Icon(Icons.save),label:const Text('Save meeting'),onPressed:busy?null:save),
   ],
  ]));
 }
}
