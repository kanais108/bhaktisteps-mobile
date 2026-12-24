import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:intl/intl.dart';
import '../../data/models/event_model.dart';
import 'observance_service.dart';
import '../../core/notifications/zoom_japa_reminders.dart';

class _Reminder {
  final String title,body;
  final tz.TZDateTime at;
  const _Reminder(this.title,this.body,this.at);
}

class CalendarRemindersScreen extends StatefulWidget{
  final String? city;
  final List<EventModel> events;
  final bool eventsAvailable;
  const CalendarRemindersScreen({super.key,required this.city,required this.events,required this.eventsAvailable});
  @override
  State<CalendarRemindersScreen> createState()=>_CalendarRemindersScreenState();
}
class _CalendarRemindersScreenState extends State<CalendarRemindersScreen>{
  final plugin=FlutterLocalNotificationsPlugin();
  static const base=81000, limit=40;
  bool festivals=true, programmes=true, busy=false;
  String status='';
  int pending=0;
  @override
  void initState(){super.initState();programmes=widget.eventsAvailable;_readPending();}
  Future<void> _init()async{
    if(kIsWeb||!(defaultTargetPlatform==TargetPlatform.android||defaultTargetPlatform==TargetPlatform.iOS))throw UnsupportedError('Mobile notifications only');
    await plugin.initialize(settings:const InitializationSettings(
      android:AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS:DarwinInitializationSettings(requestAlertPermission:false,requestBadgePermission:false,requestSoundPermission:false),
    ));
  }
  Future<void> _readPending()async{
    try{
      await _init();
      final requests=await plugin.pendingNotificationRequests();
      if(mounted)setState(()=>pending=requests.where((r)=>r.id>=base&&r.id<base+limit).length);
    }catch(_){if(mounted)setState(()=>status='Reminders are unavailable on this device.');}
  }
  Future<bool> _permission()async{
    if(defaultTargetPlatform==TargetPlatform.iOS){
      return await plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert:true,badge:false,sound:true)??false;
    }
    return await plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission()??false;
  }
  Future<void> _clear()async{
    for(var i=base;i<base+limit;i++){await plugin.cancel(id:i);}
  }
  Future<void> _apply({bool clearOnly=false})async{
    if(busy)return;
    setState((){busy=true;status='';});
    try{
      await _init();
      if(clearOnly){
        await _clear();
        if(mounted)setState(()=>status='Calendar reminders cleared.');
      }else{
        if(!await _permission())throw StateError('Notification permission is disabled. Enable it in phone settings.');
        final now=DateTime.now().toUtc(),until=now.add(const Duration(days:30));
        final rows=<_Reminder>[];
        final city=widget.city;
        // Initialize tz even when no calendar city has been selected.
        final zone=calendarZone(city??'London, UK');
        final utc=tz.getLocation('UTC');
        if(festivals&&city!=null){
          final localNow=tz.TZDateTime.from(now,zone);
          final localEnd=tz.TZDateTime.from(until,zone);
          if(localNow.year<2026||localNow.year>2027)throw StateError('Published observances are not available for this year.');
          final all=[...await loadObservances(city,localNow.year)];
          if(localEnd.year!=localNow.year&&localEnd.year<=2027)all.addAll(await loadObservances(city,localEnd.year));
          for(final o in all){
            final localDay=tz.TZDateTime(zone,o.day.year,o.day.month,o.day.day);
            if(localDay.isBefore(tz.TZDateTime(zone,localNow.year,localNow.month,localNow.day))||localDay.isAfter(until))continue;
            final when=o.startsAt!=null
              ?tz.TZDateTime.from(o.startsAt!,zone).subtract(const Duration(minutes:15))
              :tz.TZDateTime(zone,o.day.year,o.day.month,o.day.day-1,18);
            if(when.isAfter(now)&&when.isBefore(until)){
              rows.add(_Reminder(o.title,'$city • ${DateFormat('d MMM').format(o.day)} ${o.time}. Check local temple guidance.',when));
            }
          }
        }
        if(programmes&&widget.eventsAvailable){
          for(final e in widget.events.where((e)=>e.isActive&&e.groupId==null&&!(isZoomJapaTitle(e.title)&&zoomJapaUri(e.meetingUrl)!=null))){
            final when=tz.TZDateTime.from(e.startsAt.toUtc().subtract(const Duration(hours:1)),utc);
            if(when.isAfter(now)&&when.isBefore(until)){
              rows.add(_Reminder('Upcoming congregation programme','Open Bhakti Steps to see the programme details.',when));
            }
          }
        }
        rows.sort((a,b)=>a.at.compareTo(b.at));
        final unique=<_Reminder>[],seen=<String>{};
        for(final r in rows){if(seen.add('${r.at.millisecondsSinceEpoch}|${r.title}|${r.body}'))unique.add(r);}
        final existing=await plugin.pendingNotificationRequests();
        final other=existing.where((r)=>r.id<base||r.id>=base+limit).length;
        final available=defaultTargetPlatform==TargetPlatform.iOS?(60-other).clamp(0,limit).toInt():limit;
        final chosen=unique.take(available).toList();
        // Only replace existing reminders after all selected feeds have loaded successfully.
        await _clear();
        for(var i=0;i<chosen.length;i++){
          final r=chosen[i];
          await plugin.zonedSchedule(
            id:base+i,title:r.title,body:r.body,scheduledDate:r.at,
            notificationDetails:const NotificationDetails(
              android:AndroidNotificationDetails('devotional_calendar','Devotional calendar',channelDescription:'Festival and programme reminders',importance:Importance.high,priority:Priority.high),
              iOS:DarwinNotificationDetails(),
            ),androidScheduleMode:AndroidScheduleMode.inexactAllowWhileIdle,
          );
        }
        if(mounted)setState(()=>status='${chosen.length} reminders scheduled for the next 30 days. Refresh monthly or after changing city.');
      }
    }catch(e){if(mounted)setState(()=>status=e is StateError?e.message.toString():'Could not finish scheduling. Check calendar data, permissions and pending count; retry.');}
    finally{
      if(mounted){setState(()=>busy=false);await _readPending();}
    }
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Calendar Reminders')),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
       Text('Never miss a devotional occasion',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800,color:context.palette.primary)),
      const SizedBox(height:8),
      Text(widget.city??'Select a Vaishnava calendar city first.'),
      SwitchListTile(title:const Text('Vaishnava observances'),subtitle:const Text('Previous evening at 6 PM, or 15 minutes before published timed observances.'),value:festivals&&widget.city!=null,onChanged:busy||widget.city==null?null:(v)=>setState(()=>festivals=v)),
      SwitchListTile(title:const Text('Congregation programmes'),subtitle:Text(widget.eventsAvailable?'One hour before congregation events without a group assignment.':'Programmes could not be loaded. Return to the calendar and retry.'),value:programmes,onChanged:busy||!widget.eventsAvailable?null:(v)=>setState(()=>programmes=v)),
      const SizedBox(height:10),
      FilledButton.icon(onPressed:busy||(!(festivals&&widget.city!=null)&&!programmes)?null:()=>_apply(),icon:const Icon(Icons.notifications_active_outlined),label:const Text('Schedule next 30 days')),
      OutlinedButton(onPressed:busy?null:()=>_apply(clearOnly:true),child:const Text('Clear calendar reminders')),
      if(busy)const LinearProgressIndicator(),
      Text('$pending pending calendar reminders',style:const TextStyle(fontWeight:FontWeight.w700)),
      if(status.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Text(status)),
      const Text('Device-wide reminders are optional. Changing cities does not automatically replace old reminders; reschedule or clear them here. Notifications may be delayed by the operating system. Always verify Ekadashi and Parana with the local temple. Private group events are excluded. Daily Zoom Japa has separate reminder settings in Profile.'),
    ])),
  );
}
