import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../events/events_provider.dart';
import '../events/event_detail_screen.dart';

class DevotionalCalendarScreen extends ConsumerStatefulWidget {
 const DevotionalCalendarScreen({super.key});
 @override ConsumerState<DevotionalCalendarScreen> createState()=>_CalendarState();
}
class _CalendarState extends ConsumerState<DevotionalCalendarScreen>{
 DateTime selected=DateTime.now();
 late DateTime month=DateTime(selected.year,selected.month);
 String filter='All';
 bool sameDay(DateTime a,DateTime b)=>a.year==b.year&&a.month==b.month&&a.day==b.day;
 @override Widget build(BuildContext context){
  final result=ref.watch(eventsProvider);
  final first=DateTime(month.year,month.month,1);
  final count=DateTime(month.year,month.month+1,0).day;
  final offset=first.weekday-1;
  return Scaffold(backgroundColor:const Color(0xFFFFFCF6),appBar:AppBar(title:const Text('Devotional Calendar'),actions:[IconButton(tooltip:'Refresh',onPressed:()=>ref.invalidate(eventsProvider),icon:const Icon(Icons.refresh))]),body:result.when(
   loading:()=>const Center(child:CircularProgressIndicator()),
   error:(_,__)=>Center(child:TextButton(onPressed:()=>ref.invalidate(eventsProvider),child:const Text('Unable to load events. Retry'))),
   data:(events){
    final visible=events.where((e)=>e.isActive&&(filter=='All'||(filter=='My Group'?e.groupId!=null:e.groupId==null))).toList()..sort((a,b)=>a.startsAt.compareTo(b.startsAt));
    bool onDay(DateTime day,DateTime start,DateTime end){final next=DateTime(day.year,day.month,day.day+1);return start.toLocal().isBefore(next)&&end.toLocal().isAfter(DateTime(day.year,day.month,day.day));}
    final daily=visible.where((e)=>onDay(selected,e.startsAt,e.endsAt)).toList();
    return ListView(padding:const EdgeInsets.all(16),children:[
     const Text('Congregation & group programmes',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold,color:Color(0xFF25416F))),
     const Text('Events shown in your device time zone.'),
     const SizedBox(height:12),
     Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[
      Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
       IconButton(tooltip:'Previous month',onPressed:()=>setState((){month=DateTime(month.year,month.month-1);selected=month;}),icon:const Icon(Icons.chevron_left)),
       Text(DateFormat('MMMM yyyy').format(month),style:const TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
       IconButton(tooltip:'Next month',onPressed:()=>setState((){month=DateTime(month.year,month.month+1);selected=month;}),icon:const Icon(Icons.chevron_right)),
      ]),
      Row(children:['M','T','W','T','F','S','S'].map((d)=>Expanded(child:Center(child:Text(d,style:const TextStyle(color:Color(0xFF475569),fontWeight:FontWeight.w700))))).toList()),
      GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:7),itemCount:offset+count,itemBuilder:(context,i){
       if(i<offset)return const SizedBox.shrink();
       final day=DateTime(month.year,month.month,i-offset+1);
       final active=sameDay(day,selected);
       final marked=visible.any((e)=>onDay(day,e.startsAt,e.endsAt));
       return InkWell(onTap:()=>setState(()=>selected=day),borderRadius:BorderRadius.circular(10),child:Container(decoration:BoxDecoration(color:active?const Color(0xFF25416F):Colors.transparent,borderRadius:BorderRadius.circular(10)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text('${day.day}',style:TextStyle(color:active?Colors.white:const Color(0xFF1E293B),fontWeight:FontWeight.w600)),if(marked)Icon(Icons.circle,size:6,color:active?Colors.white:const Color(0xFFAD752F))])));
      }),
     ]))),
     Wrap(spacing:8,children:['All','Local','My Group'].map((v)=>ChoiceChip(label:Text(v),selected:filter==v,onSelected:(_)=>setState(()=>filter=v))).toList()),
     const SizedBox(height:12),Text(DateFormat('EEEE, d MMMM').format(selected),style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
     if(daily.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:16),child:Text('No scheduled programmes for this day.')),
     ...daily.map((e)=>Card(child:ListTile(leading:Icon(e.groupId==null?Icons.event:Icons.groups,color:const Color(0xFF25416F)),title:Text(e.title),subtitle:Text('${DateFormat('d MMM, HH:mm').format(e.startsAt.toLocal())} – ${DateFormat('d MMM, HH:mm').format(e.endsAt.toLocal())}\n${e.locationName??''}'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>EventDetailScreen(eventId:e.id)))))),
     const SizedBox(height:16),const Card(child:ListTile(leading:Icon(Icons.info_outline),title:Text('Vaishnava observances'),subtitle:Text('Location-specific Ekadashi and Parana calculations are not yet connected. No unverified dates are shown.'))),
    ]);
   }));
 }
}
