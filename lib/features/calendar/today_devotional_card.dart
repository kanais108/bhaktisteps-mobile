import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:intl/intl.dart';
import 'devotional_calendar_screen.dart';
import 'observance_service.dart';

final calendarLocationProvider=FutureProvider<String?>((ref)async{
  final p=await SharedPreferences.getInstance();
  final city=p.getString('devotional.calendar.city');
  return calendarCities.containsKey(city)?city:null;
});
final todayObservancesProvider=FutureProvider<_Today?>((ref)async{
  final city=await ref.watch(calendarLocationProvider.future);
  if(city==null)return null;
  final now=tz.TZDateTime.now(calendarZone(city));
  final day=DateTime(now.year,now.month,now.day);
  if(now.year<2026||now.year>2027)return _Today(city,day,[],null,false);
  final rows=[...await loadObservances(city,now.year)];
  final end=day.add(const Duration(days:45));
  if(end.year!=now.year&&end.year<=2027){
    try{rows.addAll(await loadObservances(city,end.year));}catch(_){}
  }
  final todays=rows.where((o)=>o.day==day).toList();
  final upcoming=rows.where((o)=>!o.day.isBefore(day)&&RegExp(r'ek[āa]da[śs][īi]',caseSensitive:false).hasMatch(o.title)&&!RegExp(r'break|paran|pāraṇ',caseSensitive:false).hasMatch(o.title)).toList()..sort((a,b)=>a.day.compareTo(b.day));
  return _Today(city,day,todays,upcoming.isEmpty?null:upcoming.first,true);
});
class _Today{
  final String city;
  final DateTime day;
  final List<Observance> rows;
  final Observance? next;
  final bool available;
  const _Today(this.city,this.day,this.rows,this.next,this.available);
}
class TodayDevotionalCard extends ConsumerWidget{
  const TodayDevotionalCard({super.key});
  @override
  Widget build(BuildContext context,WidgetRef ref){
    final result=ref.watch(todayObservancesProvider);
    Future<void> open()async{
      await Navigator.push(context,MaterialPageRoute(builder:(_)=>const DevotionalCalendarScreen()));
      if(context.mounted){
        ref.invalidate(calendarLocationProvider);
        ref.invalidate(todayObservancesProvider);
      }
    }
    return Card(color:context.palette.secondarySoft,child:InkWell(
      borderRadius:BorderRadius.circular(18),
      onTap:open,
      child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
         Row(children:[
          Icon(Icons.wb_sunny_outlined,color:context.palette.accentInk),
          SizedBox(width:8),
          Expanded(child:Text("Today's devotional calendar",style:TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:context.palette.accentInk))),
          Icon(Icons.chevron_right,color:context.palette.accentInk),
        ]),
        const SizedBox(height:7),
        result.when(
          loading:()=>const LinearProgressIndicator(),
          error:(_,__)=> Text('Calendar data unavailable. Tap to open and retry.',style:TextStyle(color:context.palette.accentInk)),
          data:(d){
            if(d==null)return  Text('Choose your city to see local observances.',style:TextStyle(color:context.palette.accentInk));
            return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text('${d.city} • ${DateFormat('EEE, d MMM').format(d.day)}',style: TextStyle(color:context.palette.accentInk,fontWeight:FontWeight.w600)),
              if(!d.available)const Text('Published calendar unavailable for this year.')
              else if(d.rows.isEmpty)const Text('No listed observances today.')
              else ...d.rows.take(2).map((o)=>Padding(padding:const EdgeInsets.only(top:4),child:Text(o.title+(o.time.isEmpty?'':' • '+o.time),style:const TextStyle(color:Color(0xFF1E293B),fontWeight:FontWeight.w700)))),
              if(d.rows.length>2)Text('+ ${d.rows.length-2} more'),
              if(d.next!=null)...[
                const Divider(),
                Text('Next Ekadashi: ${DateFormat('d MMM').format(d.next!.day)}',style: TextStyle(color:context.palette.accentInk,fontWeight:FontWeight.w800)),
                Text(d.next!.title,maxLines:2,overflow:TextOverflow.ellipsis),
              ],
            ]);
          },
        ),
      ])),
    ));
  }
}
