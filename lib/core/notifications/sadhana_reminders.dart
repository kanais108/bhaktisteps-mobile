import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const sadhanaReminderBase=83000;
const sadhanaReminderLimit=14;
String reminderDay(DateTime d)=>DateTime(d.year,d.month,d.day).toIso8601String().split('T').first;
int sadhanaReminderId(DateTime d)=>sadhanaReminderBase+
    (DateTime.utc(d.year,d.month,d.day).millisecondsSinceEpoch~/86400000)%sadhanaReminderLimit;
List<DateTime> sadhanaReminderTimes(DateTime now,int hour,int minute,{String? submittedDay}){
 if(hour<0||hour>23||minute<0||minute>59)throw ArgumentError('Invalid reminder time');
 return [for(var i=0;i<sadhanaReminderLimit;i++)
   DateTime(now.year,now.month,now.day+i,hour,minute)]
   .where((d)=>d.isAfter(now)&&reminderDay(d)!=submittedDay).toList();
}

class SadhanaReminderState{
 const SadhanaReminderState({required this.enabled,this.hour=20,this.minute=0,this.pending=0});
 final bool enabled;
 final int hour,minute,pending;
}
class SadhanaReminders{
 static final _plugin=FlutterLocalNotificationsPlugin();
 static const _owner='sadhana.reminder.owner.v1',_hour='sadhana.reminder.hour.v1',
   _minute='sadhana.reminder.minute.v1',_submitted='sadhana.reminder.submitted.v1',
   _synced='sadhana.reminder.synced.v1';
 static Future<void> _tail=Future<void>.value();
 static bool get supported=>!kIsWeb&&(defaultTargetPlatform==TargetPlatform.android||defaultTargetPlatform==TargetPlatform.iOS);
 static bool _ours(int id)=>id>=sadhanaReminderBase&&id<sadhanaReminderBase+sadhanaReminderLimit;
 static Future<T> _serial<T>(Future<T> Function() action){
  final result=_tail.then((_)=>action());_tail=result.then<void>((_){},onError:(Object _,StackTrace __){});
  return result;
 }
 static bool _signedIn(SharedPreferences p,String id)=>p.getString('user_id')==id&&(p.getString('auth_token')?.isNotEmpty??false);
 static bool _enabled(SharedPreferences p,String id)=>_signedIn(p,id)&&p.getString(_owner)==id;
 static Future<void> _init()async{
  if(!supported)throw UnsupportedError('Mobile notifications only');
  tzdata.initializeTimeZones();
  await _plugin.initialize(settings:const InitializationSettings(android:AndroidInitializationSettings('@mipmap/ic_launcher'),
   iOS:DarwinInitializationSettings(requestAlertPermission:false,requestBadgePermission:false,requestSoundPermission:false)));
 }
 static Future<bool> _permission()async{
  if(defaultTargetPlatform==TargetPlatform.iOS)return await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert:true,badge:false,sound:true)??false;
  return await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission()??false;
 }
 static Future<void> _clear()async{
  for(final r in await _plugin.pendingNotificationRequests())if(_ours(r.id))await _plugin.cancel(id:r.id);
 }
 static Future<SadhanaReminderState> state(String id)=>_serial(()async{
  final p=await SharedPreferences.getInstance();
  if(!supported||!_enabled(p,id))return const SadhanaReminderState(enabled:false);
  await _init();
  final pending=(await _plugin.pendingNotificationRequests()).where((r)=>_ours(r.id)).length;
  return SadhanaReminderState(enabled:true,hour:p.getInt(_hour)??20,minute:p.getInt(_minute)??0,pending:pending);
 });
 static Future<bool> renewalNeeded(String id)async{
  if(!supported)return false;
  final p=await SharedPreferences.getInstance();
  if(!_enabled(p,id))return false;
  final elapsed=DateTime.now().millisecondsSinceEpoch-(p.getInt(_synced)??0);
  return elapsed<0||elapsed>=1800000;
 }
 static Future<int> schedule(String id,{required int hour,required int minute,required bool askPermission,required bool todaySubmitted,String? checkedDay})=>_serial(()async{
  final p=await SharedPreferences.getInstance();
  if(!_signedIn(p,id))throw StateError('Account changed');
  if(!askPermission){
   if(!_enabled(p,id))return 0;
   hour=p.getInt(_hour)??20;minute=p.getInt(_minute)??0;
  }
  await _init();
  if(askPermission&&!await _permission())throw StateError('Notification permission not granted');
  if(!_signedIn(p,id))throw StateError('Account changed');
  if(p.getString(_owner)!=id)await p.remove(_submitted);
  await p.setString(_owner,id);await p.setInt(_hour,hour);await p.setInt(_minute,minute);await p.remove(_synced);
  final now=DateTime.now(),day=reminderDay(now);
  // A confirmed submission only suppresses the matching local civil date.
  if(todaySubmitted&&(checkedDay??day)==day)await p.setString(_submitted,day);
  final times=sadhanaReminderTimes(now,hour,minute,submittedDay:p.getString(_submitted));
  final others=(await _plugin.pendingNotificationRequests()).where((r)=>!_ours(r.id)).length;
  final available=defaultTargetPlatform==TargetPlatform.iOS?(60-others).clamp(0,sadhanaReminderLimit).toInt():sadhanaReminderLimit;
  await _clear();
  var count=0;
  for(final at in times.take(available)){
   if(!_enabled(p,id)){await _clear();return 0;}
   if(!at.isAfter(DateTime.now()))continue;
   await _plugin.zonedSchedule(id:sadhanaReminderId(at),title:'Daily Sadhana reminder',
    body:'Hare Krishna! Please record your Sadhana sheet when convenient.',
    scheduledDate:tz.TZDateTime.from(at,tz.getLocation('UTC')),
    notificationDetails:const NotificationDetails(android:AndroidNotificationDetails('sadhana_reminders','Daily Sadhana',channelDescription:'Optional Sadhana sheet reminders',importance:Importance.defaultImportance),iOS:DarwinNotificationDetails()),
    androidScheduleMode:AndroidScheduleMode.inexactAllowWhileIdle);
   count++;
  }
  await p.setInt(_synced,DateTime.now().millisecondsSinceEpoch);
  return count;
 });
 static Future<void> markSubmitted(String id,String day)=>_serial(()async{
  try{
   final p=await SharedPreferences.getInstance();
   if(!_enabled(p,id)||day!=reminderDay(DateTime.now()))return;
   await p.setString(_submitted,day);
   await _init();await _plugin.cancel(id:sadhanaReminderId(DateTime.now()));
  }catch(_){}
 });
 static Future<void> disable(String id)=>_serial(()async{
  final p=await SharedPreferences.getInstance();
  if(!_enabled(p,id))return;
  await _init();await _clear();
  for(final key in [_owner,_hour,_minute,_submitted,_synced])await p.remove(key);
 });
 static Future<void> clearForDifferentUser(String? id)=>_serial(()async{
  try{
   final p=await SharedPreferences.getInstance(),owner=p.getString(_owner);
   if(owner==null||owner==id)return;
   if(supported){await _init();await _clear();}
   for(final key in [_owner,_hour,_minute,_submitted,_synced])await p.remove(key);
  }catch(_){}
 });
}
