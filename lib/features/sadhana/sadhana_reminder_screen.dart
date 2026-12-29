import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/notifications/sadhana_reminders.dart';
import '../../core/theme/app_palette.dart';
import '../users/user_session_provider.dart';
import 'sadhana_today_provider.dart';

/// Renew a bounded local schedule when Home is visited/resumed; no background
/// service, private payload, or unsolicited notification.
class SadhanaReminderHomeLink extends ConsumerStatefulWidget{
 const SadhanaReminderHomeLink({super.key});
 @override ConsumerState<SadhanaReminderHomeLink> createState()=>_SadhanaReminderHomeLinkState();
}
class _SadhanaReminderHomeLinkState extends ConsumerState<SadhanaReminderHomeLink> with WidgetsBindingObserver{
 bool renewing=false;
 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)renew();});}
 @override void dispose(){WidgetsBinding.instance.removeObserver(this);super.dispose();}
 @override void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.resumed)renew();}
 Future<void> renew()async{
  if(!mounted||renewing||!SadhanaReminders.supported)return;
  final actor=ref.read(selectedUserProvider);
  if(actor==null)return;
  renewing=true;
  try{
   if(!await SadhanaReminders.renewalNeeded(actor.id)||!mounted||ref.read(selectedUserProvider)?.id!=actor.id)return;
   final day=reminderDay(DateTime.now());
   final entry=await ref.read(sadhanaTodayServiceProvider).getTodaySadhanaEntry(actor.id,entryDate:day);
   if(!mounted||ref.read(selectedUserProvider)?.id!=actor.id)return;
   await SadhanaReminders.schedule(actor.id,hour:20,minute:0,askPermission:false,todaySubmitted:entry!=null,checkedDay:day);
  }catch(_){}finally{renewing=false;}
 }
 @override Widget build(BuildContext context){
  final actor=ref.watch(selectedUserProvider);
  if(actor==null||!SadhanaReminders.supported)return const SizedBox.shrink();
  return Card(child:ListTile(leading:Icon(Icons.notifications_outlined,color:context.palette.primary),
   title:const Text('Daily Sadhana reminder',style:TextStyle(fontWeight:FontWeight.w700)),
   subtitle:const Text('Choose your preferred reminder time'),trailing:const Icon(Icons.chevron_right),
   onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const SadhanaReminderScreen()))));
 }
}

class SadhanaReminderScreen extends ConsumerStatefulWidget{
 const SadhanaReminderScreen({super.key});
 @override ConsumerState<SadhanaReminderScreen> createState()=>_SadhanaReminderScreenState();
}
class _SadhanaReminderScreenState extends ConsumerState<SadhanaReminderScreen>{
 late final String? owner;
 TimeOfDay time=const TimeOfDay(hour:20,minute:0);
 SadhanaReminderState? state;
 bool busy=false,error=false;
 @override void initState(){super.initState();owner=ref.read(selectedUserProvider)?.id;WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)load();});}
 bool get authorised=>mounted&&owner!=null&&ref.read(selectedUserProvider)?.id==owner;
 Future<void> load()async{
  if(!authorised)return;
  try{
   final s=await SadhanaReminders.state(owner!);
   if(authorised)setState((){state=s;time=TimeOfDay(hour:s.hour,minute:s.minute);error=false;});
  }catch(_){if(authorised)setState(()=>error=true);}
 }
 void notice(String text){if(authorised)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
 Future<void> save(bool enable)async{
  if(!authorised||busy)return;
  setState(()=>busy=true);
  try{
   if(enable){
    final day=reminderDay(DateTime.now());
    // Confirm today's state before scheduling. A failed read never claims a
    // missing submission, and never enables a new reminder silently.
    final entry=await ref.read(sadhanaTodayServiceProvider).getTodaySadhanaEntry(owner!,entryDate:day);
    if(!authorised)return;
    final n=await SadhanaReminders.schedule(owner!,hour:time.hour,minute:time.minute,askPermission:true,todaySubmitted:entry!=null,checkedDay:day);
    notice(n.toString()+' future reminders scheduled.');
   }else{await SadhanaReminders.disable(owner!);notice('Daily Sadhana reminders turned off.');}
   await load();
  }catch(_){notice('Unable to manage reminders. Check notification permission and connection.');await load();}
  finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext context){
  final actor=ref.watch(selectedUserProvider);
  if(actor==null||actor.id!=owner)return Scaffold(appBar:AppBar(title:const Text('Daily Sadhana reminder')),body:const Center(child:Text('Please sign in again.')));
  return Scaffold(appBar:AppBar(title:const Text('Daily Sadhana reminder')),body:ListView(padding:const EdgeInsets.all(16),children:[
   const Text('Set a gentle daily notification to fill your Sadhana sheet. It is optional, private to this device and can be turned off at any time.'),
   const SizedBox(height:14),
   if(!SadhanaReminders.supported)const Text('Available on Android and iPhone.')
   else if(error)TextButton.icon(onPressed:load,icon:const Icon(Icons.refresh),label:const Text('Unable to load · Retry'))
   else if(state==null)const Center(child:CircularProgressIndicator())
   else...[
    Card(color:context.palette.primarySoft,child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     Text(state!.enabled?'Reminders enabled':'Reminders off',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:18)),
     if(state!.enabled)Text(state!.pending.toString()+' pending notifications'),
     const SizedBox(height:8),
     OutlinedButton.icon(icon:const Icon(Icons.schedule),label:Text(time.format(context)),onPressed:busy?null:()async{
      final t=await showTimePicker(context:context,initialTime:time);
      if(t!=null&&authorised)setState(()=>time=t);
     }),
     FilledButton(onPressed:busy?null:()=>save(true),child:Text(state!.enabled?'Save reminder time':'Enable reminders')),
     if(state!.enabled)TextButton(onPressed:busy?null:()=>save(false),child:const Text('Turn off')),
    ]))),
    const SizedBox(height:12),
    const Text('Schedules up to 14 local days, subject to phone limits. Opening or resuming Home renews the schedule. Saving today’s sheet on this device cancels today’s reminder; changes made on another device are recognised after a successful refresh. Delivery depends on phone permissions and battery settings.'),
   ],
   if(busy)const LinearProgressIndicator(),
  ]));
 }
}
