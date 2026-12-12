import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/services/api_service.dart';
import '../users/user_session_provider.dart';
import '../sadhana/sadhana_today_provider.dart';
import '../sadhana/sadhana_history_provider.dart';
import '../home/dashboard_provider.dart';

String libraryDay(DateTime date)=>date.toIso8601String().split('T').first;
const _ink=Color(0xFF25416F);
const _blue=Color(0xFF2F6FED);
const _gold=Color(0xFFAD752F);
const _paper=Color(0xFFF8FAFC);
const _colors=[Color(0xFF315C99),Color(0xFF805A9D),Color(0xFFB36C30),Color(0xFF3A7E76)];

Map<String,dynamic> _map(dynamic value)=>value is Map?Map<String,dynamic>.from(value):{};
List<Map<String,dynamic>> _rows(dynamic value)=>value is List?value.map(_map).toList():[];
int _int(dynamic value)=>(value as num?)?.toInt()??0;
String _status(String? value)=>switch(value){'READING'=>'Reading','COMPLETED'=>'Completed',_=>'Not started'};
String _error(Object e)=>'Unable to complete request. Check the connection and try again.';

final libraryProvider=FutureProvider.autoDispose.family<List<Map<String,dynamic>>,String>((ref,day) async{
 if(ref.watch(selectedUserProvider)==null)return [];
 final response=await ref.read(apiServiceProvider).dio.get('/library',queryParameters:{'day':day});
 return _rows(response.data);
});

class LibraryScreen extends ConsumerStatefulWidget {
 const LibraryScreen({super.key});
 @override ConsumerState<LibraryScreen> createState()=>_LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen>{
 String filter='All',query='';
 String get day=>libraryDay(DateTime.now());
 @override Widget build(BuildContext context){
  final user=ref.watch(selectedUserProvider);
  final isLeader=user!=null&&user.role!='DEVOTEE';
  final result=ref.watch(libraryProvider(day));
  return Scaffold(backgroundColor:_paper,appBar:AppBar(title:const Text('Spiritual Library'),actions:[
   if(isLeader) IconButton(tooltip:'Reading reports',icon:const Icon(Icons.insights_rounded),onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const ReadingReportScreen()))),
   IconButton(tooltip:'Refresh',icon:const Icon(Icons.refresh),onPressed:()=>ref.invalidate(libraryProvider(day))),
  ]),body:result.when(
   loading:()=>const Center(child:CircularProgressIndicator()),
   error:(e,_)=>Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(_error(e),textAlign:TextAlign.center),TextButton(onPressed:()=>ref.invalidate(libraryProvider(day)),child:const Text('Retry'))]))),
   data:(books){
    final started=books.where((b)=>_map(b['progress'])['status']=='READING').toList();
    started.sort((a,b)=> (_map(b['progress'])['updatedAt']?.toString()??'').compareTo(_map(a['progress'])['updatedAt']?.toString()??''));
    final completed=books.where((b)=>_map(b['progress'])['status']=='COMPLETED').length;
    final minutes=books.fold<int>(0,(n,b)=>n+_int(b['minutesToday']));
    final visible=books.where((b){
     final state=_status(_map(b['progress'])['status']?.toString());
     return (filter=='All'||state==filter)&&(b['title'].toString().toLowerCase().contains(query.toLowerCase()));
    }).toList();
    return RefreshIndicator(onRefresh:() async{ref.invalidate(libraryProvider(day));await ref.read(libraryProvider(day).future);},child:ListView(padding:const EdgeInsets.all(16),children:[
     Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(borderRadius:BorderRadius.circular(24),gradient:const LinearGradient(colors:[_ink,_blue],begin:Alignment.topLeft,end:Alignment.bottomRight)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Read • Reflect • Grow',style:TextStyle(color:Colors.white,fontSize:24,fontWeight:FontWeight.w800)),
      const SizedBox(height:8),const Text('Explore Srila Prabhupada’s books and other devotional works on Vedabase, or track your physical book reading.',style:TextStyle(color:Colors.white70)),
      const SizedBox(height:20),Row(children:[_stat('Reading','${started.length}'),_stat('Completed','$completed'),_stat('Today','$minutes min')]),
     ])),
     if(started.isNotEmpty)...[
      const SizedBox(height:20),const Text('Continue reading',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),
      _bookTile(started.first,books.indexOf(started.first),'resume'),
     ],
     const SizedBox(height:18),TextField(onChanged:(value)=>setState(()=>query=value),decoration:InputDecoration(hintText:'Search books',prefixIcon:const Icon(Icons.search),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none))),
     const SizedBox(height:12),Wrap(spacing:8,children:['All','Not started','Reading','Completed'].map((v)=>ChoiceChip(label:Text(v),selected:filter==v,onSelected:(_)=>setState(()=>filter=v))).toList()),
     const SizedBox(height:8),const Text('Books',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),
     if(visible.isEmpty)const Padding(padding:EdgeInsets.all(24),child:Text('No books match this filter.')),
     ...visible.map((b)=>_bookTile(b,books.indexOf(b),'catalogue')),
     const SizedBox(height:8),TextButton.icon(onPressed:()=>_open(Uri.parse('https://vedabase.io/en/library/'),context),icon:const Icon(Icons.open_in_new),label:const Text('Explore the full Vedabase library')),
     const Center(child:Text('Book content is read on Vedabase. No text is copied into Bhakti Steps.',textAlign:TextAlign.center,style:TextStyle(color:Colors.black54,fontSize:12))),
    ]));
   }));
 }
 Widget _stat(String title,String value)=>Expanded(child:Column(children:[Text(value,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:19)),Text(title,style:const TextStyle(color:Colors.white70,fontSize:12))]));
 Widget _bookTile(Map<String,dynamic> book,int index,String section){
  final p=_map(book['progress']),color=_colors[index%_colors.length];
  final done=p['status']=='COMPLETED';
  final total=_int(book['units']),units=_int(p['completedUnits']);
  return TweenAnimationBuilder<double>(key:ValueKey('$section-${book['key']}'),tween:Tween(begin:0.96,end:1),duration:Duration(milliseconds:MediaQuery.disableAnimationsOf(context)?0:260),builder:(context,value,child)=>Transform.scale(scale:value,child:child),child:
    Card(color:Colors.white,margin:const EdgeInsets.symmetric(vertical:7),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18)),child:InkWell(borderRadius:BorderRadius.circular(18),onTap:()=>_detail(book),child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[
      _cover(book,color),
      const SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text(book['title'].toString(),style:const TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:_ink)),
       const SizedBox(height:5),Text(_status(p['status']?.toString()),style:TextStyle(color:done?Colors.green:_gold,fontWeight:FontWeight.w600)),
       if(p['position']!=null)Text(p['position'].toString(),maxLines:1,overflow:TextOverflow.ellipsis),
       if(total>0)...[const SizedBox(height:6),LinearProgressIndicator(value:done?1:(units/total).clamp(0.0,1.0).toDouble(),color:color,backgroundColor:color.withValues(alpha:.10)),Text('$units / $total ${book['unitLabel']}',style:const TextStyle(fontSize:12))],
       Text('${_int(book['totalMinutes'])} min recorded',style:const TextStyle(color:Colors.black54,fontSize:12))
      ])),const Icon(Icons.chevron_right)
    ])))));
 }
 Future<void> _detail(Map<String,dynamic> book) async {
  await Navigator.push(context,MaterialPageRoute(builder:(_)=>BookDetailScreen(book:book)));
  if(mounted)ref.invalidate(libraryProvider(day));
 }
}

Widget _cover(Map<String,dynamic> book,Color color,{bool large=false}){
 final key=book['key']?.toString()??'';
 final width=large?106.0:72.0,height=large?142.0:100.0;
 return Container(width:width,height:height,decoration:BoxDecoration(
   color:Colors.white,borderRadius:BorderRadius.circular(8),
   boxShadow:[BoxShadow(color:color.withValues(alpha:.18),blurRadius:9,offset:const Offset(2,4))]),
   child:ClipRRect(borderRadius:BorderRadius.circular(8),child:RegExp(r'^[a-z0-9]+width:width,height:height,padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(8),boxShadow:[BoxShadow(color:color.withValues(alpha:.22),blurRadius:8,offset:const Offset(2,4))]),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
 const Icon(Icons.auto_stories_rounded,color:Colors.white,size:28),const SizedBox(height:6),Flexible(child:Text(book['title'].toString(),textAlign:TextAlign.center,maxLines:3,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w700)))
]));

Future<void> _open(Uri uri,BuildContext context) async {
 try{
  if(uri.scheme!='https'||uri.host!='vedabase.io')throw StateError('Unsupported link');
  if(!await launchUrl(uri,mode:LaunchMode.inAppBrowserView)){
   if(!await launchUrl(uri,mode:LaunchMode.externalApplication))throw StateError('Unable to open');
  }
 }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Unable to open Vedabase.')));}
}

class BookDetailScreen extends ConsumerStatefulWidget{
 final Map<String,dynamic> book;
 const BookDetailScreen({super.key,required this.book});
 @override ConsumerState<BookDetailScreen> createState()=>_BookDetailScreenState();
}
class _BookDetailScreenState extends ConsumerState<BookDetailScreen>{
 late String status,day;
 late TextEditingController position,units,bookmark,minutes;
 bool busy=false,loadingDate=false;
 Map<String,dynamic> get book=>widget.book;
 String get bookKey=>book['key'].toString();
 String get url=>book['url'].toString();
 @override void initState(){
  super.initState(); final p=_map(book['progress']);
  status=p['status']?.toString()??'NOT_STARTED';day=libraryDay(DateTime.now());
  position=TextEditingController(text:p['position']?.toString()??'');
  units=TextEditingController(text:p['completedUnits']?.toString()??'');
  bookmark=TextEditingController(text:p['bookmarkUrl']?.toString()??'');
  minutes=TextEditingController(text:_int(book['minutesToday']).toString());
 }
 @override void dispose(){for(final c in [position,units,bookmark,minutes]){c.dispose();}super.dispose();}
 void _notify(String message){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));}
 bool _validLink(String link){if(link.isEmpty)return true;final u=Uri.tryParse(link),root=Uri.parse(url);return u!=null&&u.scheme=='https'&&u.host==root.host&&u.port==root.port&&u.userInfo.isEmpty&&(u.path==root.path.substring(0,root.path.length-1)||u.path.startsWith(root.path));}
 Future<void> _chooseDay() async{
  final picked=await showDatePicker(context:context,initialDate:DateTime.parse(day),firstDate:DateTime(2024),lastDate:DateTime.now());
  if(picked==null||!mounted)return;
  final next=libraryDay(picked);if(next==day)return;
  setState(()=>loadingDate=true);
  try{
   final response=await ref.read(apiServiceProvider).dio.get('/library',queryParameters:{'day':next});
   if(!mounted)return;
   final item=_rows(response.data).firstWhere((b)=>b['key']==bookKey,orElse:()=>{});
   setState((){day=next;minutes.text=_int(item['minutesToday']).toString();});
  }catch(e){_notify(_error(e));}finally{if(mounted)setState(()=>loadingDate=false);}
 }
 Future<void> _save() async{
  final count=units.text.trim().isEmpty?null:int.tryParse(units.text.trim());
  final time=int.tryParse(minutes.text.trim());
  final max=book['units'] as num?;
  if((units.text.trim().isNotEmpty&&(count==null||count<0||count>(max??10000)))||time==null||time<0||time>1440){_notify('Check completed units and reading minutes (0–1440).');return;}
  if(!_validLink(bookmark.text.trim())){_notify('Enter a Vedabase link belonging to this book.');return;}
  setState(()=>busy=true);
  try{
   final api=ref.read(apiServiceProvider).dio;
   await api.put('/library/$bookKey/entry',data:{'status':status,'position':position.text.trim(),'completedUnits':count,'bookmarkUrl':bookmark.text.trim(),'entryDate':day,'minutes':time});
   ref.invalidate(libraryProvider(day));ref.invalidate(libraryProvider(libraryDay(DateTime.now())));
   ref.invalidate(libraryMinutesProvider(day));ref.invalidate(sadhanaEntryForDateProvider(day));
   ref.invalidate(sadhanaTodayEntryProvider);ref.invalidate(sadhanaHistoryProvider);ref.invalidate(dashboardProvider);
   _notify(status=='COMPLETED'?'Book completed. Wonderful progress!':'Reading progress saved.');
   if(mounted&&status=='COMPLETED'){
    await showDialog<void>(context:context,builder:(context)=>AlertDialog(content:Column(mainAxisSize:MainAxisSize.min,children:[
      TweenAnimationBuilder<double>(tween:Tween(begin:.5,end:1),duration:Duration(milliseconds:MediaQuery.disableAnimationsOf(context)?0:550),curve:Curves.easeOutBack,builder:(_,value,child)=>Transform.scale(scale:value,child:child),child:const Icon(Icons.local_florist_rounded,color:_gold,size:76)),
      const SizedBox(height:16),const Text('Book completed',style:TextStyle(fontWeight:FontWeight.w800,fontSize:22)),const Text('Every page is a step in devotional study.',textAlign:TextAlign.center)
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Hare Krishna'))]));
   }
  }catch(e){_notify('Unable to save reading progress. Please retry. Saving again replaces the daily total.');}finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> _history() async{
  try{
   final r=await ref.read(apiServiceProvider).dio.get('/library/$bookKey/history');
   if(!mounted)return;final logs=_rows(r.data);
   await showModalBottomSheet<void>(context:context,showDragHandle:true,builder:(context)=>SafeArea(child:ListView(padding:const EdgeInsets.all(18),children:[
    const Text('Reading history',style:TextStyle(fontWeight:FontWeight.bold,fontSize:20)),
    if(logs.isEmpty)const ListTile(title:Text('No reading logs yet')),
    ...logs.map((l)=>ListTile(title:Text(l['entryDate'].toString().split('T').first),trailing:Text('${l['minutes']} min')))
   ])));
  }catch(e){_notify(_error(e));}
 }
 @override Widget build(BuildContext context){
  final count=int.tryParse(units.text)??0,total=_int(book['units']);
  final progress=status=='COMPLETED'?1.0:status=='NOT_STARTED'||total==0?0.0:(count/total).clamp(0.0,1.0).toDouble();
  return Scaffold(backgroundColor:_paper,appBar:AppBar(title:const Text('Book details'),actions:[IconButton(tooltip:'Reading history',onPressed:busy?null:_history,icon:const Icon(Icons.history_rounded))]),body:ListView(padding:const EdgeInsets.all(16),children:[
   Row(children:[_cover(book,_colors[0],large:true),const SizedBox(width:18),Expanded(child:Text(book['title'].toString(),style:const TextStyle(fontSize:23,fontWeight:FontWeight.w900,color:_ink)))]),
   const SizedBox(height:18),FilledButton.icon(onPressed:()=>_open(Uri.parse(_validLink(bookmark.text.trim())&&bookmark.text.trim().isNotEmpty?bookmark.text.trim():url),context),icon:const Icon(Icons.menu_book_rounded),label:const Text('Read / continue on Vedabase')),
   const Text('Reading opens in a secure browser. Return here to update your progress.',textAlign:TextAlign.center,style:TextStyle(fontSize:12,color:Colors.black54)),
   const SizedBox(height:20),const Text('Reading status',style:TextStyle(fontWeight:FontWeight.w800,fontSize:18)),
   Wrap(spacing:8,children:['NOT_STARTED','READING','COMPLETED'].map((v)=>ChoiceChip(label:Text(_status(v)),selected:status==v,onSelected:busy?null:(_)=>setState((){status=v;if(v=='COMPLETED'&&total>0)units.text='$total';if(v=='NOT_STARTED')units.text='0';}))).toList()),
   const SizedBox(height:12),TextField(controller:position,enabled:!busy,maxLength:200,decoration:const InputDecoration(labelText:'Current chapter / verse',hintText:'e.g. Chapter 4, verse 8',border:OutlineInputBorder())),
   TextField(controller:units,enabled:!busy,onChanged:(_)=>setState((){}),inputFormatters:[FilteringTextInputFormatter.digitsOnly],keyboardType:TextInputType.number,decoration:InputDecoration(labelText:'Completed ${book['unitLabel']}',helperText:total>0?'Out of $total':'Optional',border:const OutlineInputBorder())),
   const SizedBox(height:12),if(total>0)TweenAnimationBuilder<double>(tween:Tween(end:progress),duration:Duration(milliseconds:MediaQuery.disableAnimationsOf(context)?0:400),builder:(_,value,__)=>LinearProgressIndicator(value:value)),
   const SizedBox(height:18),TextField(controller:bookmark,enabled:!busy,maxLength:500,keyboardType:TextInputType.url,decoration:const InputDecoration(labelText:'Bookmark URL (optional)',hintText:'Paste a Vedabase chapter or verse link',border:OutlineInputBorder())),
   const SizedBox(height:16),const Text('Record reading time',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
   ListTile(contentPadding:EdgeInsets.zero,title:Text(day),trailing:const Icon(Icons.calendar_month),onTap:busy||loadingDate?null:_chooseDay),
   if(loadingDate)const LinearProgressIndicator(),
   TextField(controller:minutes,enabled:!busy&&!loadingDate,keyboardType:TextInputType.number,inputFormatters:[FilteringTextInputFormatter.digitsOnly],decoration:const InputDecoration(labelText:'Total minutes for this book on this date',helperText:'Includes physical books. Save replaces the daily total.',border:OutlineInputBorder())),
   const SizedBox(height:12),const Text('Reading minutes are included in the combined Sadhana reading total. Do not enter the same minutes manually again.',style:TextStyle(color:_ink)),
   const SizedBox(height:16),FilledButton.icon(onPressed:busy||loadingDate?null:_save,icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.save_rounded),label:Text(busy?'Saving…':'Save reading progress')),
  ]));
 }
}

class ReadingReportScreen extends ConsumerStatefulWidget{
 const ReadingReportScreen({super.key});
 @override ConsumerState<ReadingReportScreen> createState()=>_ReadingReportScreenState();
}
class _ReadingReportScreenState extends ConsumerState<ReadingReportScreen>{
 late DateTimeRange range;
 late Future<Map<String,dynamic>> result;
 @override void initState(){super.initState();final now=DateTime.now();range=DateTimeRange(start:now.subtract(const Duration(days:29)),end:now);result=_load();}
 Future<Map<String,dynamic>> _load()async{
  final r=await ref.read(apiServiceProvider).dio.get('/library/report',queryParameters:{'fromDate':libraryDay(range.start),'toDate':libraryDay(range.end)});
  return _map(r.data);
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Reading reports')),body:Column(children:[
  ListTile(title:Text('${libraryDay(range.start)} — ${libraryDay(range.end)}'),trailing:const Icon(Icons.date_range),onTap:()async{final selected=await showDateRangePicker(context:context,firstDate:DateTime(2024),lastDate:DateTime.now(),initialDateRange:range);if(selected!=null&&mounted)setState((){range=selected;result=_load();});}),
  Expanded(child:FutureBuilder<Map<String,dynamic>>(future:result,builder:(context,snapshot){
   if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
   if(snapshot.hasError)return Center(child:TextButton(onPressed:()=>setState(()=>result=_load()),child:const Text('Unable to load. Retry')));
   final data=snapshot.data??{},rows=_rows(data['reading']),progress=_rows(data['progress']);
   return ListView(padding:const EdgeInsets.all(16),children:[
    Text('${rows.fold<int>(0,(n,r)=>n+_int(r['minutes']))} minutes recorded',style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
    const Text('Reading totals (selected period)'),if(rows.isEmpty)const ListTile(title:Text('No reading recorded')),
    ...rows.map((r)=>ListTile(title:Text(r['fullName'].toString()),subtitle:Text((r['bookTitle']??r['bookKey']).toString()),trailing:Text('${r['minutes']} min'))),
    const Divider(),const Text('Current book progress (all time)',style:TextStyle(fontWeight:FontWeight.w800)),if(progress.isEmpty)const ListTile(title:Text('No saved progress')),
    ...progress.map((p)=>ListTile(title:Text(_map(p['user'])['fullName']?.toString()??''),subtitle:Text('${p['bookTitle']??p['bookKey']} · ${p['position']??""}'),trailing:Text(_status(p['status']?.toString()))))
   ]);
  }))
 ]));
}
).hasMatch(key)
     ? Image.asset('assets/book_covers/$key.jpg',fit:BoxFit.contain,width:width,height:height,
         semanticLabel:'Cover of ${book['title']}',errorBuilder:(_,__,___)=>_placeholderCover(book,color,width,height))
     : _placeholderCover(book,color,width,height)));
}

Widget _placeholderCover(Map<String,dynamic> book,Color color,double width,double height)=>Container(width:72,height:96,padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(8),boxShadow:[BoxShadow(color:color.withValues(alpha:.22),blurRadius:8,offset:const Offset(2,4))]),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
 const Icon(Icons.auto_stories_rounded,color:Colors.white,size:28),const SizedBox(height:6),Flexible(child:Text(book['title'].toString(),textAlign:TextAlign.center,maxLines:3,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w700)))
]));

Future<void> _open(Uri uri,BuildContext context) async {
 try{
  if(uri.scheme!='https'||uri.host!='vedabase.io')throw StateError('Unsupported link');
  if(!await launchUrl(uri,mode:LaunchMode.inAppBrowserView)){
   if(!await launchUrl(uri,mode:LaunchMode.externalApplication))throw StateError('Unable to open');
  }
 }catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Unable to open Vedabase.')));}
}

class BookDetailScreen extends ConsumerStatefulWidget{
 final Map<String,dynamic> book;
 const BookDetailScreen({super.key,required this.book});
 @override ConsumerState<BookDetailScreen> createState()=>_BookDetailScreenState();
}
class _BookDetailScreenState extends ConsumerState<BookDetailScreen>{
 late String status,day;
 late TextEditingController position,units,bookmark,minutes;
 bool busy=false,loadingDate=false;
 Map<String,dynamic> get book=>widget.book;
 String get bookKey=>book['key'].toString();
 String get url=>book['url'].toString();
 @override void initState(){
  super.initState(); final p=_map(book['progress']);
  status=p['status']?.toString()??'NOT_STARTED';day=libraryDay(DateTime.now());
  position=TextEditingController(text:p['position']?.toString()??'');
  units=TextEditingController(text:p['completedUnits']?.toString()??'');
  bookmark=TextEditingController(text:p['bookmarkUrl']?.toString()??'');
  minutes=TextEditingController(text:_int(book['minutesToday']).toString());
 }
 @override void dispose(){for(final c in [position,units,bookmark,minutes]){c.dispose();}super.dispose();}
 void _notify(String message){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));}
 bool _validLink(String link){if(link.isEmpty)return true;final u=Uri.tryParse(link),root=Uri.parse(url);return u!=null&&u.scheme=='https'&&u.host==root.host&&u.port==root.port&&u.userInfo.isEmpty&&(u.path==root.path.substring(0,root.path.length-1)||u.path.startsWith(root.path));}
 Future<void> _chooseDay() async{
  final picked=await showDatePicker(context:context,initialDate:DateTime.parse(day),firstDate:DateTime(2024),lastDate:DateTime.now());
  if(picked==null||!mounted)return;
  final next=libraryDay(picked);if(next==day)return;
  setState(()=>loadingDate=true);
  try{
   final response=await ref.read(apiServiceProvider).dio.get('/library',queryParameters:{'day':next});
   if(!mounted)return;
   final item=_rows(response.data).firstWhere((b)=>b['key']==bookKey,orElse:()=>{});
   setState((){day=next;minutes.text=_int(item['minutesToday']).toString();});
  }catch(e){_notify(_error(e));}finally{if(mounted)setState(()=>loadingDate=false);}
 }
 Future<void> _save() async{
  final count=units.text.trim().isEmpty?null:int.tryParse(units.text.trim());
  final time=int.tryParse(minutes.text.trim());
  final max=book['units'] as num?;
  if((units.text.trim().isNotEmpty&&(count==null||count<0||count>(max??10000)))||time==null||time<0||time>1440){_notify('Check completed units and reading minutes (0–1440).');return;}
  if(!_validLink(bookmark.text.trim())){_notify('Enter a Vedabase link belonging to this book.');return;}
  setState(()=>busy=true);
  try{
   final api=ref.read(apiServiceProvider).dio;
   await api.put('/library/$bookKey/entry',data:{'status':status,'position':position.text.trim(),'completedUnits':count,'bookmarkUrl':bookmark.text.trim(),'entryDate':day,'minutes':time});
   ref.invalidate(libraryProvider(day));ref.invalidate(libraryProvider(libraryDay(DateTime.now())));
   ref.invalidate(libraryMinutesProvider(day));ref.invalidate(sadhanaEntryForDateProvider(day));
   ref.invalidate(sadhanaTodayEntryProvider);ref.invalidate(sadhanaHistoryProvider);ref.invalidate(dashboardProvider);
   _notify(status=='COMPLETED'?'Book completed. Wonderful progress!':'Reading progress saved.');
   if(mounted&&status=='COMPLETED'){
    await showDialog<void>(context:context,builder:(context)=>AlertDialog(content:Column(mainAxisSize:MainAxisSize.min,children:[
      TweenAnimationBuilder<double>(tween:Tween(begin:.5,end:1),duration:Duration(milliseconds:MediaQuery.disableAnimationsOf(context)?0:550),curve:Curves.easeOutBack,builder:(_,value,child)=>Transform.scale(scale:value,child:child),child:const Icon(Icons.local_florist_rounded,color:_gold,size:76)),
      const SizedBox(height:16),const Text('Book completed',style:TextStyle(fontWeight:FontWeight.w800,fontSize:22)),const Text('Every page is a step in devotional study.',textAlign:TextAlign.center)
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Hare Krishna'))]));
   }
  }catch(e){_notify('Unable to save reading progress. Please retry. Saving again replaces the daily total.');}finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> _history() async{
  try{
   final r=await ref.read(apiServiceProvider).dio.get('/library/$bookKey/history');
   if(!mounted)return;final logs=_rows(r.data);
   await showModalBottomSheet<void>(context:context,showDragHandle:true,builder:(context)=>SafeArea(child:ListView(padding:const EdgeInsets.all(18),children:[
    const Text('Reading history',style:TextStyle(fontWeight:FontWeight.bold,fontSize:20)),
    if(logs.isEmpty)const ListTile(title:Text('No reading logs yet')),
    ...logs.map((l)=>ListTile(title:Text(l['entryDate'].toString().split('T').first),trailing:Text('${l['minutes']} min')))
   ])));
  }catch(e){_notify(_error(e));}
 }
 @override Widget build(BuildContext context){
  final count=int.tryParse(units.text)??0,total=_int(book['units']);
  final progress=status=='COMPLETED'?1.0:status=='NOT_STARTED'||total==0?0.0:(count/total).clamp(0.0,1.0).toDouble();
  return Scaffold(backgroundColor:_paper,appBar:AppBar(title:const Text('Book details'),actions:[IconButton(tooltip:'Reading history',onPressed:busy?null:_history,icon:const Icon(Icons.history_rounded))]),body:ListView(padding:const EdgeInsets.all(16),children:[
   Row(children:[_cover(book,_colors[0]),const SizedBox(width:18),Expanded(child:Text(book['title'].toString(),style:const TextStyle(fontSize:23,fontWeight:FontWeight.w900,color:_ink)))]),
   const SizedBox(height:18),FilledButton.icon(onPressed:()=>_open(Uri.parse(_validLink(bookmark.text.trim())&&bookmark.text.trim().isNotEmpty?bookmark.text.trim():url),context),icon:const Icon(Icons.menu_book_rounded),label:const Text('Read / continue on Vedabase')),
   const Text('Reading opens in a secure browser. Return here to update your progress.',textAlign:TextAlign.center,style:TextStyle(fontSize:12,color:Colors.black54)),
   const SizedBox(height:20),const Text('Reading status',style:TextStyle(fontWeight:FontWeight.w800,fontSize:18)),
   Wrap(spacing:8,children:['NOT_STARTED','READING','COMPLETED'].map((v)=>ChoiceChip(label:Text(_status(v)),selected:status==v,onSelected:busy?null:(_)=>setState((){status=v;if(v=='COMPLETED'&&total>0)units.text='$total';if(v=='NOT_STARTED')units.text='0';}))).toList()),
   const SizedBox(height:12),TextField(controller:position,enabled:!busy,maxLength:200,decoration:const InputDecoration(labelText:'Current chapter / verse',hintText:'e.g. Chapter 4, verse 8',border:OutlineInputBorder())),
   TextField(controller:units,enabled:!busy,onChanged:(_)=>setState((){}),inputFormatters:[FilteringTextInputFormatter.digitsOnly],keyboardType:TextInputType.number,decoration:InputDecoration(labelText:'Completed ${book['unitLabel']}',helperText:total>0?'Out of $total':'Optional',border:const OutlineInputBorder())),
   const SizedBox(height:12),if(total>0)TweenAnimationBuilder<double>(tween:Tween(end:progress),duration:Duration(milliseconds:MediaQuery.disableAnimationsOf(context)?0:400),builder:(_,value,__)=>LinearProgressIndicator(value:value)),
   const SizedBox(height:18),TextField(controller:bookmark,enabled:!busy,maxLength:500,keyboardType:TextInputType.url,decoration:const InputDecoration(labelText:'Bookmark URL (optional)',hintText:'Paste a Vedabase chapter or verse link',border:OutlineInputBorder())),
   const SizedBox(height:16),const Text('Record reading time',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
   ListTile(contentPadding:EdgeInsets.zero,title:Text(day),trailing:const Icon(Icons.calendar_month),onTap:busy||loadingDate?null:_chooseDay),
   if(loadingDate)const LinearProgressIndicator(),
   TextField(controller:minutes,enabled:!busy&&!loadingDate,keyboardType:TextInputType.number,inputFormatters:[FilteringTextInputFormatter.digitsOnly],decoration:const InputDecoration(labelText:'Total minutes for this book on this date',helperText:'Includes physical books. Save replaces the daily total.',border:OutlineInputBorder())),
   const SizedBox(height:12),const Text('Reading minutes are included in the combined Sadhana reading total. Do not enter the same minutes manually again.',style:TextStyle(color:_ink)),
   const SizedBox(height:16),FilledButton.icon(onPressed:busy||loadingDate?null:_save,icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.save_rounded),label:Text(busy?'Saving…':'Save reading progress')),
  ]));
 }
}

class ReadingReportScreen extends ConsumerStatefulWidget{
 const ReadingReportScreen({super.key});
 @override ConsumerState<ReadingReportScreen> createState()=>_ReadingReportScreenState();
}
class _ReadingReportScreenState extends ConsumerState<ReadingReportScreen>{
 late DateTimeRange range;
 late Future<Map<String,dynamic>> result;
 @override void initState(){super.initState();final now=DateTime.now();range=DateTimeRange(start:now.subtract(const Duration(days:29)),end:now);result=_load();}
 Future<Map<String,dynamic>> _load()async{
  final r=await ref.read(apiServiceProvider).dio.get('/library/report',queryParameters:{'fromDate':libraryDay(range.start),'toDate':libraryDay(range.end)});
  return _map(r.data);
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Reading reports')),body:Column(children:[
  ListTile(title:Text('${libraryDay(range.start)} — ${libraryDay(range.end)}'),trailing:const Icon(Icons.date_range),onTap:()async{final selected=await showDateRangePicker(context:context,firstDate:DateTime(2024),lastDate:DateTime.now(),initialDateRange:range);if(selected!=null&&mounted)setState((){range=selected;result=_load();});}),
  Expanded(child:FutureBuilder<Map<String,dynamic>>(future:result,builder:(context,snapshot){
   if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
   if(snapshot.hasError)return Center(child:TextButton(onPressed:()=>setState(()=>result=_load()),child:const Text('Unable to load. Retry')));
   final data=snapshot.data??{},rows=_rows(data['reading']),progress=_rows(data['progress']);
   return ListView(padding:const EdgeInsets.all(16),children:[
    Text('${rows.fold<int>(0,(n,r)=>n+_int(r['minutes']))} minutes recorded',style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
    const Text('Reading totals (selected period)'),if(rows.isEmpty)const ListTile(title:Text('No reading recorded')),
    ...rows.map((r)=>ListTile(title:Text(r['fullName'].toString()),subtitle:Text((r['bookTitle']??r['bookKey']).toString()),trailing:Text('${r['minutes']} min'))),
    const Divider(),const Text('Current book progress (all time)',style:TextStyle(fontWeight:FontWeight.w800)),if(progress.isEmpty)const ListTile(title:Text('No saved progress')),
    ...progress.map((p)=>ListTile(title:Text(_map(p['user'])['fullName']?.toString()??''),subtitle:Text('${p['bookTitle']??p['bookKey']} · ${p['position']??""}'),trailing:Text(_status(p['status']?.toString()))))
   ]);
  }))
 ]));
}
