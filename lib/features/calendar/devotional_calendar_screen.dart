import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/devotional_motion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../events/events_provider.dart';
import '../events/event_detail_screen.dart';
import '../../data/models/event_model.dart';
import 'observance_service.dart';
import 'calendar_location_screen.dart';
import 'calendar_reminders_screen.dart';
import 'today_devotional_card.dart';
import 'package:timezone/timezone.dart' as tz;

class DevotionalCalendarScreen extends ConsumerStatefulWidget {
  const DevotionalCalendarScreen({super.key});
  @override
  ConsumerState<DevotionalCalendarScreen> createState()=>_CalendarState();
}
class _CalendarState extends ConsumerState<DevotionalCalendarScreen>{
  DateTime selected=DateTime.now();
  late DateTime month=DateTime(selected.year,selected.month);
  String filter='All';
  bool agenda=false;
  String? city;
  Future<List<Observance>>? observances;

  @override
  void initState(){super.initState();_restoreCity();}
  Future<void> _restoreCity()async{
    final p=await SharedPreferences.getInstance();
    final saved=p.getString('devotional.calendar.city');
    if(!mounted||city!=null||saved==null||!calendarCities.containsKey(saved))return;
    final local=tz.TZDateTime.now(calendarZone(saved));
    setState((){city=saved;selected=DateTime(local.year,local.month,local.day);month=DateTime(local.year,local.month);observances=loadObservances(saved,month.year);});
  }
  Future<void> _chooseCity(String? value)async{
    if(value==null)return;
    final local=tz.TZDateTime.now(calendarZone(value));
    setState((){city=value;selected=DateTime(local.year,local.month,local.day);month=DateTime(local.year,local.month);observances=loadObservances(value,month.year);});
    final p=await SharedPreferences.getInstance();
    await p.setString('devotional.calendar.city',value);
    if(mounted){ref.invalidate(calendarLocationProvider);ref.invalidate(todayObservancesProvider);}
  }
  void _changeMonth(int delta){
    final next=DateTime(month.year,month.month+delta);
    setState((){
      if(next.year!=month.year&&city!=null)observances=loadObservances(city!,next.year);
      month=next;selected=next;
    });
  }
  void _refresh(){
    ref.invalidate(eventsProvider);
    ref.invalidate(todayObservancesProvider);
    if(city!=null)setState(()=>observances=loadObservances(city!,month.year,refresh:true));
  }
  bool sameDay(DateTime a,DateTime b)=>a.year==b.year&&a.month==b.month&&a.day==b.day;
  bool onDay(DateTime day,DateTime start,DateTime end){
    final next=DateTime(day.year,day.month,day.day+1);
    return start.toLocal().isBefore(next)&&end.toLocal().isAfter(DateTime(day.year,day.month,day.day));
  }

  @override
  Widget build(BuildContext context){
    final events=ref.watch(eventsProvider);
    final first=DateTime(month.year,month.month,1);
    final count=DateTime(month.year,month.month+1,0).day;
    final offset=first.weekday-1;
    final today=city==null?DateTime.now():tz.TZDateTime.now(calendarZone(city!));
    return Scaffold(
      backgroundColor:context.palette.background,
      appBar:AppBar(title:const Text('Devotional Calendar'),actions:[IconButton(tooltip:'Refresh',onPressed:_refresh,icon:const Icon(Icons.refresh))]),
      body:FutureBuilder<List<Observance>>(future:observances,builder:(context,snapshot){
        final allEvents=events.asData?.value??<EventModel>[];
        final visible=allEvents.where((e)=>e.isActive&&(filter=='All'||(filter=='My Group'&&e.groupId!=null)||(filter=='Local'&&e.groupId==null))).toList()..sort((a,b)=>a.startsAt.compareTo(b.startsAt));
        final showVani=filter=='All'||filter=='Vaishnava';
        final festivalList=showVani&&snapshot.connectionState==ConnectionState.done&&!snapshot.hasError?(snapshot.data??<Observance>[]):<Observance>[];
        final daily=visible.where((e)=>onDay(selected,e.startsAt,e.endsAt)).toList();
        final dailyVani=festivalList.where((e)=>sameDay(selected,e.day)).toList();
        final agendaDays=List.generate(count,(i)=>DateTime(month.year,month.month,i+1)).where((day)=>visible.any((e)=>onDay(day,e.startsAt,e.endsAt))||festivalList.any((e)=>sameDay(day,e.day))).toList();
        return ListView(padding:const EdgeInsets.all(16),children:[
           Text('Plan your devotional days',style:TextStyle(fontSize:21,fontWeight:FontWeight.w800,letterSpacing:-.4,color:context.palette.primary)),
          const SizedBox(height:10),
          Card(child:ListTile(
            leading: Icon(Icons.location_on_outlined,color:context.palette.primary),
            title:Text(city??'Choose calendar location'),
            subtitle:const Text('Search city, country or recent locations'),
            trailing:const Icon(Icons.chevron_right),
            onTap:()async{
              final value=await Navigator.push<String>(context,MaterialPageRoute(builder:(_)=>CalendarLocationScreen(selected:city)));
              if(mounted&&value!=null)await _chooseCity(value);
            },
          )),
          const SizedBox(height:8),
          Card(child:ListTile(
            leading: Icon(Icons.notifications_outlined,color:context.palette.primary),
            title:const Text('Reminders'),
            subtitle:Text(events.isLoading?'Loading local programmes…':'Schedule or clear upcoming reminders'),
            trailing:const Icon(Icons.chevron_right),
            onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>CalendarRemindersScreen(city:city,events:allEvents,eventsAvailable:events.asData!=null))),
          )),
          const Padding(padding:EdgeInsets.symmetric(vertical:8),child:Text('Observances use the selected city time. Congregation programmes use your device time.')),
          if(city==null)const Text('Select a city to view Vaishnava observances.'),
          if(city!=null&&(month.year<2026||month.year>2027))const Text('Published observance files are available for 2026 and 2027 only.'),
          if(snapshot.connectionState==ConnectionState.waiting)const LinearProgressIndicator(),
          if(snapshot.hasError)TextButton.icon(onPressed:_refresh,icon:const Icon(Icons.refresh),label:const Text('Could not load Vaishnava calendar. Retry')),
          if(events.isLoading)const LinearProgressIndicator(),
          if(events.hasError)TextButton(onPressed:()=>ref.invalidate(eventsProvider),child:const Text('Could not load congregation programmes. Retry')),
          Wrap(spacing:8,children:[ChoiceChip(label:const Text('Month'),avatar:const Icon(Icons.calendar_month_outlined,size:16),selected:!agenda,onSelected:(_)=>setState(()=>agenda=false)),ChoiceChip(label:const Text('Agenda'),avatar:const Icon(Icons.view_agenda_outlined,size:16),selected:agenda,onSelected:(_)=>setState(()=>agenda=true))]),
          const SizedBox(height:8),
          DevotionalReveal(child:Card(margin:EdgeInsets.zero,child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[
            Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
              IconButton(tooltip:'Previous month',onPressed:()=>_changeMonth(-1),icon:const Icon(Icons.chevron_left)),
              Flexible(child:Text(DateFormat('MMMM yyyy').format(month),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:18))),
              IconButton(tooltip:'Next month',onPressed:()=>_changeMonth(1),icon:const Icon(Icons.chevron_right)),
            ]),
            if(!agenda)...[
            Row(children:['M','T','W','T','F','S','S'].map((d)=>Expanded(child:Center(child:Text(d,style:const TextStyle(color:Color(0xFF475569),fontWeight:FontWeight.w700))))).toList()),
            GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:7,mainAxisExtent:42+(MediaQuery.textScalerOf(context).scale(14)-14).clamp(0.0,30.0).toDouble()),itemCount:offset+count,itemBuilder:(context,i){
              if(i<offset)return const SizedBox.shrink();
              final day=DateTime(month.year,month.month,i-offset+1);
              final active=sameDay(day,selected);
              final isToday=sameDay(day,today);
              final local=visible.any((e)=>onDay(day,e.startsAt,e.endsAt));
              final festival=festivalList.any((e)=>sameDay(day,e.day));
              return Semantics(button:true,selected:active,label:DateFormat('d MMMM yyyy').format(day),child:InkWell(onTap:()=>setState(()=>selected=day),borderRadius:BorderRadius.circular(10),child:AnimatedContainer(duration:devotionalMotionDuration(context,milliseconds:180),curve:Curves.easeOutCubic,decoration:BoxDecoration(color:active?context.palette.primary:Colors.transparent,borderRadius:BorderRadius.circular(14),border:isToday&&!active?Border.all(color:context.palette.accentInk,width:1.5):null),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
                Text('${day.day}',style:TextStyle(color:active?Colors.white:const Color(0xFF1E293B),fontWeight:FontWeight.w600)),
                Row(mainAxisAlignment:MainAxisAlignment.center,children:[
                  if(local)Icon(Icons.circle,size:6,color:active?Colors.white:context.palette.primary),
                  if(festival)Icon(Icons.circle,size:6,color:active?const Color(0xFFFDE68A):context.palette.accentInk),
                ]),
              ]))));
            }),
            ]else if(agendaDays.isEmpty)
              const Padding(padding:EdgeInsets.all(16),child:Text('No loaded programmes or observances for this month.'))
            else ...agendaDays.map((day){
              final festivalNames=festivalList.where((e)=>sameDay(day,e.day)).map((e)=>e.title).toList();
              final programmeNames=visible.where((e)=>onDay(day,e.startsAt,e.endsAt)).map((e)=>e.title).toList();
              final names=[...festivalNames,...programmeNames];
              return Padding(padding:const EdgeInsets.only(top:8),child:ListTile(
                contentPadding:const EdgeInsets.symmetric(horizontal:8,vertical:5),
                shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12)),
                tileColor:context.palette.background,
                leading:Container(width:44,padding:const EdgeInsets.symmetric(vertical:5),decoration:BoxDecoration(color:context.palette.primarySoft,borderRadius:BorderRadius.circular(9)),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(DateFormat('EEE').format(day),style: TextStyle(fontSize:10,color:context.palette.primary)),Text('${day.day}',style: TextStyle(fontWeight:FontWeight.w800,fontSize:17,color:context.palette.primary))])),
                title:Text(names.first,maxLines:2,overflow:TextOverflow.ellipsis),
                subtitle:Text('${festivalNames.length} observances · ${programmeNames.length} programmes'),
                trailing:const Icon(Icons.chevron_right),
                onTap:()=>setState((){selected=day;agenda=false;}),
              ));
            }),
          ])))),
          Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:(){final c=city;final now=c==null?DateTime.now():tz.TZDateTime.now(calendarZone(c));setState((){if(month.year!=now.year&&c!=null)observances=loadObservances(c,now.year);selected=DateTime(now.year,now.month,now.day);month=DateTime(now.year,now.month);});},icon:const Icon(Icons.today_outlined),label:const Text('Today'))),
          const SizedBox(height:10),
           Wrap(spacing:12,children:[Text('● Programmes',style:TextStyle(color:context.palette.primary,fontWeight:FontWeight.w600)),Text('● Vaishnava',style:TextStyle(color:context.palette.accentInk,fontWeight:FontWeight.w600))]),
          Wrap(spacing:8,children:['All','Vaishnava','Local','My Group'].map((v)=>ChoiceChip(label:Text(v),selected:filter==v,onSelected:(_)=>setState(()=>filter=v))).toList()),
          const SizedBox(height:12),
          Text(DateFormat('EEEE, d MMMM').format(selected),style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
          if(daily.isEmpty&&dailyVani.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:16),child:Text('No loaded events for this day.')),
          ...dailyVani.map((e)=>Card(margin:const EdgeInsets.only(bottom:8),child:ListTile(
            leading: Icon(Icons.wb_sunny_outlined,color:context.palette.accentInk),
            title:Text(e.title),
            subtitle:Text([if(e.time.isNotEmpty)e.time,city??'',if(e.description.isNotEmpty)e.description].join('\n')),
            isThreeLine:e.description.isNotEmpty,
          ))),
          ...daily.map((e)=>Card(margin:const EdgeInsets.only(bottom:8),child:ListTile(
            leading:Icon(e.groupId==null?Icons.event:Icons.groups,color:context.palette.primary),
            title:Text(e.title),
            subtitle:Text('${DateFormat('d MMM, HH:mm').format(e.startsAt.toLocal())} – ${DateFormat('d MMM, HH:mm').format(e.endsAt.toLocal())}\n${e.locationName??''}'),
            trailing:const Icon(Icons.chevron_right),
            onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>EventDetailScreen(eventId:e.id))),
          ))),
          const Padding(padding:EdgeInsets.symmetric(vertical:16),child:Text('Vaishnava data: VaisnavaCalendar.info (Gcal 11). Confirm fasting and breaking-fast times with your local temple.',style:TextStyle(fontSize:12,color:Color(0xFF475569)))),
        ]);
      }),
    );
  }
}
