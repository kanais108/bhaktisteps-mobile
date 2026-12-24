import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/devotional_motion.dart';
import '../../core/widgets/devotional_loading_card.dart';
import '../../data/services/api_service.dart';
import '../users/user_session_provider.dart';
import 'leadership_models.dart';
import 'leadership_operations_models.dart';

enum LeadershipOperation {
  care('Devotee Care', Icons.volunteer_activism_outlined),
  announcements('Announcements', Icons.campaign_outlined),
  zoom('Zoom Japa attendance', Icons.video_camera_front_outlined),
  reports('Consolidated reports', Icons.description_outlined),
  inbox('My announcements', Icons.inbox_outlined);
  const LeadershipOperation(this.title,this.icon);
  final String title;
  final IconData icon;
}

typedef OperationsRequest = ({String actorId, String resource});
final leadershipResourceProvider = FutureProvider.autoDispose.family<Object?, OperationsRequest>((ref, request) async {
  final actor = ref.watch(selectedUserProvider);
  if (actor == null || actor.id != request.actorId ||
      (!actor.isLeader && !['inbox','preferences'].contains(request.resource))) {
    throw StateError('Access required');
  }
  final token=CancelToken();
  ref.onDispose(() => token.cancel());
  final response=await ref.read(apiServiceProvider).dio.get('/leadership/'+request.resource,cancelToken:token);
  return response.data;
},retry:(_,__)=>null);

class LeadershipOperationLink extends StatelessWidget {
  const LeadershipOperationLink({super.key,required this.operation,required this.subtitle});
  final LeadershipOperation operation;
  final String subtitle;
  @override
  Widget build(BuildContext context)=>Card(child:ListTile(
    leading:Icon(operation.icon,color:context.palette.primary),
    title:Text(operation.title,style:const TextStyle(fontWeight:FontWeight.w700)),
    subtitle:Text(subtitle),trailing:const Icon(Icons.chevron_right_rounded),
    onTap:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>LeadershipOperationsScreen(operation:operation)))));
}
class LeadershipCareLink extends ConsumerWidget {
  const LeadershipCareLink({super.key});
  @override Widget build(BuildContext context,WidgetRef ref){
    final actor=ref.watch(selectedUserProvider);
    if(actor==null||!actor.isLeader)return const SizedBox.shrink();
    final result=ref.watch(leadershipResourceProvider((actorId:actor.id,resource:'care')));
    String subtitle='Personal meetings and follow-up reminders';
    final data=result.asData?.value;
    if(data is List){
      try{
        final now=DateTime.now();
        final count=operationRows(data).where((r)=>['Overdue','Due within 24 hours'].contains(careStatus(r,now))).length;
        subtitle=count==0?'No follow-ups due within 24 hours':count.toString()+' due or overdue';
      }catch(_){}
    }
    return LeadershipOperationLink(operation:LeadershipOperation.care,subtitle:subtitle);
  }
}
class AnnouncementsHomeLink extends ConsumerWidget {
  const AnnouncementsHomeLink({super.key});
  @override Widget build(BuildContext context,WidgetRef ref){
    if(ref.watch(selectedUserProvider)==null)return const SizedBox.shrink();
    return const LeadershipOperationLink(operation:LeadershipOperation.inbox,subtitle:'Read updates from your leaders');
  }
}

class LeadershipOperationsScreen extends ConsumerStatefulWidget {
  const LeadershipOperationsScreen({super.key,required this.operation});
  final LeadershipOperation operation;
  @override ConsumerState<LeadershipOperationsScreen> createState()=>_LeadershipOperationsState();
}
class _LeadershipOperationsState extends ConsumerState<LeadershipOperationsScreen>{
  late final String? owner;
  final title=TextEditingController(), message=TextEditingController(), exportText=TextEditingController();
  String? memberId;
  String category=careCategories.first;
  DateTime? due;
  bool busy=false, push=false;
  int days=7;
  String search='';
  final recipients=<String>{};
  Map<String,dynamic>? pendingAnnouncement;
  SignedJapaExport? importedReport;
  final matches=<int,String>{};

  @override void initState(){super.initState();owner=ref.read(selectedUserProvider)?.id;}
  @override void dispose(){title.dispose();message.dispose();exportText.dispose();super.dispose();}
  bool get authorized {
    if(!mounted)return false;
    final actor=ref.read(selectedUserProvider);
    return actor!=null&&actor.id==owner&&(widget.operation==LeadershipOperation.inbox||actor.isLeader);
  }
  OperationsRequest request(String resource)=>(actorId:owner!,resource:resource);
  void refresh(String resource){if(authorized)ref.invalidate(leadershipResourceProvider(request(resource)));}
  void notify(String text){if(authorized)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
  Future<void> work(Future<void> Function(Dio api) action)async{
    if(busy||!authorized)return;
    setState(()=>busy=true);
    try{await action(ref.read(apiServiceProvider).dio);}
    catch(_){notify('Unable to complete the request. Check your access or connection and retry.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<bool> confirm(String heading,String body,String button)async{
    if(!authorized)return false;
    final result=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(heading),content:Text(body),actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(button)),
      ]));
    return result==true&&authorized;
  }
  Widget heading(String text)=>Padding(padding:const EdgeInsets.only(top:18,bottom:8),
    child:Text(text,style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)));
  Widget action(String text,VoidCallback? onTap)=>Padding(padding:const EdgeInsets.symmetric(vertical:8),
    child:SizedBox(width:double.infinity,child:FilledButton(onPressed:busy?null:onTap,child:Text(text))));
  Widget load(String resource,Widget Function(Object? data) builder){
    final result=ref.watch(leadershipResourceProvider(request(resource)));
    return result.when(skipLoadingOnRefresh:false,skipLoadingOnReload:false,
      loading:()=>const DevotionalLoadingCard(label:'Loading…'),
      error:(_,__)=>Card(child:ListTile(title:const Text('Unable to load this information'),
        trailing:IconButton(tooltip:'Retry',onPressed:()=>refresh(resource),icon:const Icon(Icons.refresh)))),
      data:(data){try{return builder(data);}catch(_){return const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('Unexpected response. Refresh and try again.')));}},
    );
  }
  Widget dropdown(List<OperationRow> roster,String? value,ValueChanged<String?> changed,{String label='Choose a devotee'}){
    final ids=roster.map((r)=>r['id']).toSet();
    return DropdownButtonFormField<String>(
      key:ValueKey(label+':'+(value??'')),initialValue:ids.contains(value)?value:null,isExpanded:true,
      decoration:InputDecoration(labelText:label),
      items:roster.map((r)=>DropdownMenuItem<String>(value:r['id'] as String,child:Text(r['fullName'].toString(),overflow:TextOverflow.ellipsis))).toList(),
      onChanged:busy?null:changed,
    );
  }
  String localStamp(Object? value){
    final date=DateTime.tryParse(value?.toString()??'');
    return date==null?'Date unavailable':DateFormat('d MMM yyyy, h:mm a').format(date.toLocal());
  }
  @override Widget build(BuildContext context){
    final actor=ref.watch(selectedUserProvider);
    if(actor==null||actor.id!=owner||(widget.operation!=LeadershipOperation.inbox&&!actor.isLeader)){
      return Scaffold(appBar:AppBar(title:Text(widget.operation.title)),
        body:const Center(child:Padding(padding:EdgeInsets.all(24),child:Text('Sign in with an authorised account.'))));
    }
    return Scaffold(backgroundColor:context.palette.background,
      appBar:AppBar(title:Text(widget.operation.title),actions:[
        if(widget.operation!=LeadershipOperation.reports)IconButton(tooltip:'Refresh',onPressed:busy?null:(){
          final resources=switch(widget.operation){
            LeadershipOperation.care=>['care','roster'],
            LeadershipOperation.announcements=>['announcements','roster'],
            LeadershipOperation.zoom=>['zoom','roster'],
            LeadershipOperation.inbox=>['inbox','preferences'],
            LeadershipOperation.reports=><String>[],
          };
          for(final resource in resources){refresh(resource);}
        },icon:const Icon(Icons.refresh)),
      ]),
      body:SafeArea(top:false,child:ListView(padding:const EdgeInsets.fromLTRB(16,8,16,24),children:[
        if(busy)const LinearProgressIndicator(),
        DevotionalReveal(child:switch(widget.operation){
          LeadershipOperation.care=>carePanel(),
          LeadershipOperation.announcements=>announcementPanel(),
          LeadershipOperation.zoom=>zoomPanel(),
          LeadershipOperation.inbox=>inboxPanel(),
          LeadershipOperation.reports=>reportPanel(),
        }),
      ])),
    );
  }

  Widget carePanel()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const Text('Plan personal care for assigned devotees. Reminders appear here; no confidential notes are stored.'),
    heading('Schedule a follow-up'),
    load('roster',(data){
      final roster=operationRows(data);
      if(roster.isEmpty)return const Text('No devotees assigned for personal care.');
      return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        dropdown(roster,memberId,(v)=>setState(()=>memberId=v)),
        const SizedBox(height:12),
        DropdownButtonFormField<String>(initialValue:category,isExpanded:true,
          decoration:const InputDecoration(labelText:'Follow-up type'),
          items:careCategories.map((c)=>DropdownMenuItem(value:c,child:Text(c))).toList(),
          onChanged:busy?null:(v){if(v!=null)setState(()=>category=v);}),
        const SizedBox(height:8),
        OutlinedButton.icon(icon:const Icon(Icons.calendar_month_outlined),
          label:Text(due==null?'Choose date and time':localStamp(due!.toIso8601String())),
          onPressed:busy?null:()async{
            final now=DateTime.now();
            final selected=await showDatePicker(context:context,initialDate:now,firstDate:now,lastDate:now.add(const Duration(days:365)));
            if(selected==null||!authorized)return;
            final time=await showTimePicker(context:context,initialTime:TimeOfDay.now());
            if(time==null||!authorized)return;
            final chosen=DateTime(selected.year,selected.month,selected.day,time.hour,time.minute);
            if(!chosen.isAfter(DateTime.now())){notify('Choose a future time.');return;}
            setState(()=>due=chosen);
          }),
        action('Schedule follow-up',memberId==null||due==null||!roster.any((r)=>r['id']==memberId)?null:()=>work((api)async{
          await api.post('/leadership/care',data:{'memberId':memberId,'category':category,'dueAt':due!.toUtc().toIso8601String()});
          if(!authorized)return;
          setState(()=>due=null);refresh('care');notify('Follow-up scheduled.');
        })),
      ]);
    }),
    heading('My follow-ups'),
    load('care',(data){
      final rows=operationRows(data),now=DateTime.now();
      final dueCount=rows.where((r)=>['Overdue','Due within 24 hours'].contains(careStatus(r,now))).length;
      return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Card(color:context.palette.primarySoft,child:Padding(padding:const EdgeInsets.all(16),
          child:Text(dueCount.toString()+' due or overdue',style:const TextStyle(fontWeight:FontWeight.w800)))),
        if(rows.isEmpty)const Padding(padding:EdgeInsets.all(12),child:Text('No follow-ups scheduled.')),
        for(final row in rows) Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(row['member']['fullName'].toString(),style:const TextStyle(fontWeight:FontWeight.w800)),
          Text(row['category'].toString()),Text(localStamp(row['dueAt'])),
          Text(careStatus(row,now),style:TextStyle(color:context.palette.primary,fontWeight:FontWeight.w700)),
          Wrap(spacing:8,children:[
            if(row['completedAt']==null) TextButton.icon(icon:const Icon(Icons.check),label:const Text('Complete'),
              onPressed:busy?null:()=>work((api)async{await api.patch('/leadership/care/'+row['id'].toString()+'/complete');refresh('care');notify('Follow-up completed.');})),
            TextButton.icon(icon:const Icon(Icons.delete_outline),label:const Text('Remove'),onPressed:busy?null:()async{
              if(await confirm('Remove follow-up?','This removes only your scheduled follow-up.','Remove')){
                await work((api)async{await api.delete('/leadership/care/'+row['id'].toString());refresh('care');notify('Follow-up removed.');});
              }
            }),
          ]),
        ]))),
      ]);
    }),
  ]);

  Widget announcementPanel()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const Text('Send updates to selected devotees. Do not include private information. Generic push alerts only go to opted-in devices.'),
    heading('New announcement'),
    if(pendingAnnouncement!=null)...[
      const Card(child:Padding(padding:EdgeInsets.all(14),child:Text('A confirmed request is pending. Retry the same request without creating a duplicate.'))),
      action('Retry confirmed send',()=>sendAnnouncement()),
      TextButton(onPressed:busy?null:()async{
        if(await confirm('Discard pending draft?','The previous send might already have reached recipients. Review Sent announcements first.','Discard')){
          setState(()=>pendingAnnouncement=null);refresh('announcements');
        }
      },child:const Text('Discard pending draft')),
    ]else...[
      TextField(controller:title,enabled:!busy,maxLength:100,decoration:const InputDecoration(labelText:'Title')),
      TextField(controller:message,enabled:!busy,maxLines:4,maxLength:600,decoration:const InputDecoration(labelText:'Announcement')),
      const SizedBox(height:8),
      SwitchListTile.adaptive(contentPadding:EdgeInsets.zero,title:const Text('Send optional push alert'),
        subtitle:const Text('Only members who enabled alerts'),value:push,onChanged:busy?null:(v)=>setState(()=>push=v)),
      load('roster',(data){
        final roster=operationRows(data),available=roster.map((r)=>r['id']).toSet();
        final visible=roster.where((r)=>r['fullName'].toString().toLowerCase().contains(search.toLowerCase())).toList();
        return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(recipients.where(available.contains).length.toString()+' selected · choose up to 200'),
          TextField(enabled:!busy,onChanged:(v)=>setState(()=>search=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),labelText:'Find recipient')),
          for(final row in visible)CheckboxListTile(contentPadding:EdgeInsets.zero,title:Text(row['fullName'].toString()),
            value:recipients.contains(row['id']),onChanged:busy?null:(v)=>setState((){
              final id=row['id'] as String;
              if(v==true&&recipients.length<200)recipients.add(id);
              if(v==false)recipients.remove(id);
            })),
          action('Review and send',recipients.isEmpty?null:()async{
            final ids=recipients.where(available.contains).toList(),t=title.text.trim(),m=message.text.trim();
            if(ids.isEmpty||t.isEmpty||t.length>100||m.isEmpty||m.length>600){notify('Enter title, message and recipients.');return;}
            if(!await confirm('Send announcement?', 'To '+ids.length.toString()+' selected devotees.\n\n'+t+'\n'+m+'\n\n'+(push?'Also request an opt-in push alert.':'In-app inbox only.'),'Send'))return;
            setState(()=>pendingAnnouncement={'memberIds':ids,'title':t,'body':m,'push':push,'requestId':operationRequestId()});
            await sendAnnouncement();
          }),
        ]);
      }),
    ],
    heading('Sent announcements'),
    load('announcements',(data){
      final rows=operationRows(data);
      return Column(children:[
        if(rows.isEmpty)const Text('No announcements sent.'),
        for(final row in rows)Card(child:ListTile(title:Text(row['title'].toString()),
          subtitle:Text(localStamp(row['createdAt'])+'\nRecipients: '+row['_count']['recipients'].toString()+' · Push: '+row['pushStatus'].toString()+' ('+row['pushSent'].toString()+' accepted, '+row['pushFailed'].toString()+' failed)'))),
      ]);
    }),
  ]);
  Future<void> sendAnnouncement()=>work((api)async{
    final response=await api.post('/leadership/announcements',data:pendingAnnouncement);
    if(!authorized)return;
    final result=Map<String,dynamic>.from(response.data as Map);
    setState((){pendingAnnouncement=null;recipients.clear();title.clear();message.clear();push=false;});
    refresh('announcements');
    notify('Saved to '+result['recipients'].toString()+' inboxes. Push: '+result['pushStatus'].toString()+'.');
  });

  Widget inboxPanel()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const Text('Announcements sent specifically to you by authorised leaders.'),
    load('preferences',(data){
      final enabled=(data as Map)['pushEnabled']==true;
      return Card(child:SwitchListTile.adaptive(title:const Text('Announcement push alerts'),
        subtitle:const Text('Optional. Device notification permission is also required.'),
        value:enabled,onChanged:busy?null:(v)=>work((api)async{
          await api.patch('/leadership/preferences',data:{'pushEnabled':v});refresh('preferences');
        })));
    }),
    heading('Inbox'),
    load('inbox',(data){
      final rows=operationRows(data);
      return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(rows.isEmpty)const Text('No announcements yet.'),
        for(final row in rows)Card(color:row['readAt']==null?context.palette.primarySoft:Colors.white,
          child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(row['title'].toString(),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),
            const SizedBox(height:6),Text(row['body'].toString()),
            const SizedBox(height:6),Text(row['owner']['fullName'].toString()+' · '+localStamp(row['createdAt']),style:Theme.of(context).textTheme.bodySmall),
            if(row['readAt']==null)TextButton(onPressed:busy?null:()=>work((api)async{
              await api.patch('/leadership/inbox/'+row['id'].toString()+'/read');refresh('inbox');
            }),child:const Text('Mark as read')),
          ]))),
      ]);
    }),
  ]);

  Widget zoomPanel()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const Text('In the Zoom report admin portal, open “Bhakti Steps import export” for a saved Daily Zoom Japa report. Copy the signed export and review each match. Display names are never matched automatically.'),
    heading('Import a Japa report'),
    if(importedReport==null)...[
      TextField(controller:exportText,enabled:!busy,maxLines:3,decoration:const InputDecoration(labelText:'Signed report envelope')),
      TextButton.icon(icon:const Icon(Icons.content_paste),label:const Text('Paste from clipboard'),onPressed:busy?null:()async{
        final value=await Clipboard.getData(Clipboard.kTextPlain);
        if(authorized&&value?.text!=null)exportText.text=value!.text!;
      }),
      action('Review participants',(){
        try{
          final report=SignedJapaExport.parse(exportText.text.trim());
          setState((){importedReport=report;matches.clear();exportText.clear();});
        }catch(_){notify('Invalid export. Copy the signed report from the Zoom admin portal.');}
      }),
    ]else...[
      Text(importedReport!.day+' · '+importedReport!.timezone+' · '+importedReport!.participants.length.toString()+' report rows'),
      TextButton(onPressed:busy?null:()=>setState((){importedReport=null;matches.clear();}),child:const Text('Choose a different report')),
      load('roster',(data){
        final roster=operationRows(data),report=importedReport!;
        return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          for(var i=0;i<report.participants.length;i++)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Text(report.participants[i]['name'].toString()+' · '+report.participants[i]['minutes'].toString()+' min',style:const TextStyle(fontWeight:FontWeight.w700)),
            dropdown(roster.where((r)=>!matches.values.contains(r['id'])||matches[i]==r['id']).toList(),matches[i],(v)=>setState((){if(v!=null&&(matches.length<200||matches.containsKey(i)))matches[i]=v;}),label:'Match participant '+(i+1).toString()),
            if(matches.containsKey(i))TextButton(onPressed:busy?null:()=>setState(()=>matches.remove(i)),child:const Text('Clear match')),
          ]))),
          action('Import '+matches.length.toString()+' reviewed matches',matches.isEmpty?null:()async{
            if(!await confirm('Confirm attendance matches','Import only the '+matches.length.toString()+' explicitly matched devotees. Unmatched rows will be skipped. Existing report/member records are not overwritten.','Import'))return;
            await work((api)async{
              final result=await api.post('/leadership/zoom/import',data:report.request(matches));
              if(!authorized)return;
              setState((){importedReport=null;matches.clear();});
              refresh('zoom');notify('Imported '+result.data['imported'].toString()+'; duplicates skipped: '+result.data['duplicates'].toString()+'.');
            });
          }),
        ]);
      }),
    ],
    heading('Reviewed attendance'),
    load('zoom',(data){
      final rows=operationRows(data);
      return Column(children:[
        if(rows.isEmpty)const Text('No reviewed Zoom attendance imported.'),
        for(final row in rows)Card(child:ListTile(
          title:Text(row['member']['fullName'].toString()),
          subtitle:Text(row['sessionDay'].toString().split('T').first+' · '+row['timezone'].toString()),
          trailing:Text(row['minutes'].toString()+' min'))),
      ]);
    }),
  ]);

  Future<void> asyncEmailReport()async{
    if(!await confirm('Email confidential report?','Send the consolidated Excel report for the selected period to your account email.','Send email'))return;
    await work((api)async{
      await api.post('/leadership/report/email',data:{'day':leadershipDay(DateTime.now()),'days':days.toString()},
        options:Options(receiveTimeout:const Duration(seconds:60)));
      notify('Email request accepted.');
    });
  }

  Widget reportPanel()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const Text('Export consolidated Sadhana, daily trends and reviewed Zoom Japa attendance for your authorised scope. The workbook excludes private notes and contact details.'),
    const SizedBox(height:14),
    Wrap(spacing:8,children:[for(final n in [7,30])ChoiceChip(label:Text('Last '+n.toString()+' days'),selected:days==n,onSelected:busy?null:(_)=>setState(()=>days=n))]),
    action('Download consolidated Excel',()=>work((api)async{
      final day=leadershipDay(DateTime.now());
      final response=await api.get<List<int>>('/leadership/report',
        queryParameters:{'day':day,'days':days},options:Options(responseType:ResponseType.bytes,receiveTimeout:const Duration(seconds:60)));
      if(!authorized)return;
      final bytes=response.data;
      if(bytes==null||bytes.isEmpty)throw const FormatException('Empty report');
      final dir=await getTemporaryDirectory();
      final file=File(dir.path+'/leadership-'+day+'-'+operationRequestId()+'.xlsx');
      await file.writeAsBytes(bytes,flush:true);
      if(!authorized){await file.delete();return;}
      final opened=await OpenFilex.open(file.path);
      notify(opened.type==ResultType.done?'Report downloaded.':'Report downloaded, but no viewer could open it.');
    })),
    action('Email report to my account',()=>asyncEmailReport()),
    const Text('Handle exported member reports confidentially. Email goes only to your current account address.'),

  ]);
}
