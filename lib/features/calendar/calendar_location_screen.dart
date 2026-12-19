import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'observance_service.dart';

class CalendarLocationScreen extends StatefulWidget {
  final String? selected;
  const CalendarLocationScreen({super.key,this.selected});
  @override
  State<CalendarLocationScreen> createState()=>_CalendarLocationScreenState();
}
class _CalendarLocationScreenState extends State<CalendarLocationScreen>{
  String query='';
  String country='All countries';
  List<String> saved=[];
  @override
  void initState(){super.initState();_load();}
  Future<void> _load() async {
    final p=await SharedPreferences.getInstance();
    if(mounted)setState(()=>saved=(p.getStringList('devotional.calendar.recentCities')??[]).where(calendarCities.containsKey).toList());
  }
  String _country(String city)=>calendarCities[city]!.$1.split('[').last.replaceAll(']','');
  Future<void> _pick(String city)async{
    final p=await SharedPreferences.getInstance();
    await p.setStringList('devotional.calendar.recentCities',[city,...saved.where((s)=>s!=city)].take(5).toList());
    if(mounted)Navigator.pop(context,city);
  }
  @override
  Widget build(BuildContext context){
    final countries=calendarCities.keys.map(_country).toSet().toList()..sort();
    final q=query.trim().toLowerCase();
    final cities=calendarCities.keys.where((c)=>(country=='All countries'||_country(c)==country)&&('$c ${calendarCities[c]!.$1}').toLowerCase().contains(q)).toList()..sort();
    Widget cityTile(String c)=>ListTile(
      key:ValueKey(c),
      leading: Icon(Icons.location_on_outlined,color:context.palette.primary),
      title:Text(c,style:const TextStyle(fontWeight:FontWeight.w700,color:Color(0xFF1E293B))),
      subtitle:Text('${_country(c)} • ${calendarCities[c]!.$2}'),
      trailing:Icon(c==widget.selected?Icons.check_circle:Icons.chevron_right,color:context.palette.primary),
      onTap:()=>_pick(c),
    );
    return Scaffold(
      appBar:AppBar(title:const Text('Calendar Location')),
      body:SafeArea(child:Column(children:[
        Padding(padding:const EdgeInsets.fromLTRB(16,12,16,8),child:TextField(
          onChanged:(v)=>setState(()=>query=v),
          decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search city or country'),
        )),
        Padding(padding:const EdgeInsets.symmetric(horizontal:16),child:DropdownButtonFormField<String>(
          initialValue:country,isExpanded:true,
          decoration:const InputDecoration(labelText:'Country'),
          items:['All countries',...countries].map((c)=>DropdownMenuItem(value:c,child:Text(c))).toList(),
          onChanged:(v){if(v!=null)setState(()=>country=v);},
        )),
        Padding(padding:const EdgeInsets.all(16),child:Text('${cities.length} published locations · Select the city used for fasting and festival timings. Congregation membership is unchanged.',style:const TextStyle(color:Color(0xFF475569)))),
        Expanded(child:ListView(children:[
          if(q.isEmpty&&country=='All countries'&&saved.isNotEmpty)...[
            const Padding(padding:EdgeInsets.symmetric(horizontal:16,vertical:8),child:Text('Recently selected',style:TextStyle(fontWeight:FontWeight.w800))),
            ...saved.map((c)=>KeyedSubtree(key:ValueKey('recent-$c'),child:cityTile(c))),
            const Divider(),
          ],
          if(cities.isEmpty)const Padding(padding:EdgeInsets.all(20),child:Text('No published city found. Try another spelling or a nearby supported city, and confirm timings with your local temple.')),
          ...cities.map(cityTile),
        ])),
      ])),
    );
  }
}
