import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/devotional_motion.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'dart:async';
import '../../core/widgets/devotional_loading_card.dart';
import '../../data/services/api_service.dart';
import '../users/user_session_provider.dart';
import '../sadhana/sadhana_today_provider.dart';
import '../sadhana/sadhana_history_provider.dart';
import '../home/dashboard_provider.dart';

String libraryDay(DateTime date)=>date.toIso8601String().split('T').first;
const _colors=[Color(0xFF315C99),Color(0xFF805A9D),Color(0xFFB36C30),Color(0xFF3A7E76)];

Map<String,dynamic> _map(dynamic value)=>value is Map?Map<String,dynamic>.from(value):{};
List<Map<String,dynamic>> _rows(dynamic value)=>value is List?value.map(_map).toList():[];
int _int(dynamic value)=>(value as num?)?.toInt()??0;
String _searchKey(String value) {
 var result=value.toLowerCase();
 const groups={'a':'āáàâä','i':'īíìîï','u':'ūúùûü','r':'ṛṝ','l':'ḷḹ','s':'śṣ','n':'ñṅṇ','m':'ṁṃ','t':'ṭ','d':'ḍ','h':'ḥ','e':'éèê','o':'óòô'};
 for(final entry in groups.entries){for(final char in entry.value.split('')){result=result.replaceAll(char,entry.key);}}
 return result.replaceAll(RegExp(r'[\u0300-\u036f]'),'').replaceAll(RegExp(r'[^a-z0-9]+'),'').replaceAll('krishna','krsna').replaceAll('krishn','krsn').replaceAll('shrimad','srimad').replaceAll('shri','sri');
}
String _status(String? value)=>switch(value){'READING'=>'Reading','COMPLETED'=>'Completed',_=>'Not started'};
String _error(Object e)=>'Unable to complete request. Check the connection and try again.';

final libraryProvider=FutureProvider.autoDispose.family<List<Map<String,dynamic>>,String>((ref,day) async{
 if(ref.watch(selectedUserProvider)==null)return [];
 final link=ref.keepAlive();
 final expiry=Timer(const Duration(minutes:3),link.close);
 ref.onDispose(expiry.cancel);
 final response=await ref.read(apiServiceProvider).dio.get('/library',queryParameters:{'day':day});
 return _rows(response.data);
});

class LibraryScreen extends ConsumerStatefulWidget {
 const LibraryScreen({super.key});
 @override ConsumerState<LibraryScreen> createState()=>_LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen>{
 String filter='All',query='';
 bool gridView=true;
 String get day=>libraryDay(DateTime.now());
 @override Widget build(BuildContext context){
  final user=ref.watch(selectedUserProvider);
  final isLeader=user!=null&&user.role!='DEVOTEE';
  final result=ref.watch(libraryProvider(day));
  return Scaffold(backgroundColor:context.palette.background,appBar:AppBar(title:const Text('Spiritual Library'),actions:[
   if(isLeader) IconButton(tooltip:'Reading reports',icon:const Icon(Icons.insights_rounded),onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const ReadingReportScreen()))),
   IconButton(tooltip:'Refresh',icon:const Icon(Icons.refresh),onPressed:()=>ref.invalidate(libraryProvider(day))),
  ]),body:result.when(
   loading:()=>ListView(padding:const EdgeInsets.all(16),children:const [DevotionalLoadingCard(label:'Loading your library'),SizedBox(height:12),DevotionalLoadingCard(label:'Loading reading progress')]),
   error:(e,_)=>Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(_error(e),textAlign:TextAlign.center),TextButton(onPressed:()=>ref.invalidate(libraryProvider(day)),child:const Text('Retry'))]))),
   data:(books){
    final started=books.where((b)=>_map(b['progress'])['status']=='READING').toList();
    started.sort((a,b)=> (_map(b['progress'])['updatedAt']?.toString()??'').compareTo(_map(a['progress'])['updatedAt']?.toString()??''));
    final completed=books.where((b)=>_map(b['progress'])['status']=='COMPLETED').length;
    final minutes=books.fold<int>(0,(n,b)=>n+_int(b['minutesToday']));
    final visible=books.where((b){
     final state=_status(_map(b['progress'])['status']?.toString());
     return (filter=='All'||state==filter)&&(_searchKey(b['title'].toString()).contains(_searchKey(query)));
    }).toList();
    return RefreshIndicator(onRefresh:() async{ref.invalidate(libraryProvider(day));await ref.read(libraryProvider(day).future);},child:CustomScrollView(physics:const AlwaysScrollableScrollPhysics(),slivers:[
     SliverPadding(padding:const EdgeInsets.fromLTRB(16,16,16,0),sliver:SliverList(delegate:SliverChildListDelegate([
     TextField(onChanged:(value)=>setState(()=>query=value),decoration:InputDecoration(hintText:'Search books',prefixIcon:const Icon(Icons.search),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none))),
     const SizedBox(height:12),
     DevotionalReveal(child:Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(borderRadius:BorderRadius.circular(24),gradient: LinearGradient(colors:[context.palette.primary,context.palette.primaryDark],begin:Alignment.topLeft,end:Alignment.bottomRight)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Row(children:[Icon(Icons.auto_stories_outlined,color:context.palette.accent,size:26),SizedBox(width:10),Expanded(child:Text('Your reading journey',style:TextStyle(color:Colors.white,fontSize:19,fontWeight:FontWeight.w800)))]),
      const SizedBox(height:14),Row(children:[_stat('Reading','${started.length}'),_stat('Completed','$completed'),_stat('Today','$minutes min')]),
     ]))),
     if(started.isNotEmpty)...[
      const SizedBox(height:20),const Text('Continue reading',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),
      _bookTile(started.first,books.indexOf(started.first),'resume'),
      Align(alignment:Alignment.centerRight,child:FilledButton.icon(onPressed:()=>_detail(started.first,resume:true),icon:const Icon(Icons.auto_stories_outlined),label:const Text('Resume reading'))),
     ],
     const SizedBox(height:12),SingleChildScrollView(scrollDirection:Axis.horizontal,child:Wrap(spacing:8,children:['All','Not started','Reading','Completed'].map((v)=>ChoiceChip(label:Text(v),selected:filter==v,onSelected:(_)=>setState(()=>filter=v))).toList())),
     const SizedBox(height:8),Row(children:[ Expanded(child:Text('Explore books',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold,color:context.palette.primary))),IconButton(tooltip:'Grid view',isSelected:gridView,selectedIcon: Icon(Icons.grid_view_rounded,color:context.palette.primary),icon:const Icon(Icons.grid_view_outlined),onPressed:()=>setState(()=>gridView=true)),IconButton(tooltip:'List view',isSelected:!gridView,selectedIcon: Icon(Icons.view_list_rounded,color:context.palette.primary),icon:const Icon(Icons.view_list_outlined),onPressed:()=>setState(()=>gridView=false))]),
     if(visible.isEmpty)const Padding(padding:EdgeInsets.all(24),child:Text('No books match this filter.')),
     ]))),
     if(gridView) SliverPadding(padding:const EdgeInsets.symmetric(horizontal:16),sliver:SliverGrid(delegate:SliverChildBuilderDelegate((context,i)=>_gridBook(visible[i],books.indexOf(visible[i])),childCount:visible.length),gridDelegate:SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent:MediaQuery.textScalerOf(context).scale(14)>20?250:180,mainAxisExtent:248+(MediaQuery.textScalerOf(context).scale(14)-14).clamp(0.0,40.0).toDouble()*4,crossAxisSpacing:10,mainAxisSpacing:10))),
     if(!gridView) SliverPadding(padding:const EdgeInsets.symmetric(horizontal:16),sliver:SliverList(delegate:SliverChildBuilderDelegate((context,i)=>_bookTile(visible[i],books.indexOf(visible[i]),'catalogue'),childCount:visible.length))),
     SliverPadding(padding:const EdgeInsets.all(16),sliver:SliverList(delegate:SliverChildListDelegate([
     const SizedBox(height:8),TextButton.icon(onPressed:()=>_open(Uri.parse('https://vedabase.io/en/library/'),context),icon:const Icon(Icons.open_in_new),label:const Text('Explore the full Vedabase library')),
     const Center(child:Text('Book content is read on Vedabase. No text is copied into Bhakti Steps.',textAlign:TextAlign.center,style:TextStyle(color:Colors.black54,fontSize:12))),
    ]))),
    ]));
   }));
 }
 Widget _gridBook(Map<String,dynamic> book,int index){
  final p=_map(book['progress']),color=_colors[index%_colors.length];
  return Card(key:ValueKey('grid-${book['key']}'),color:Colors.white,margin:EdgeInsets.zero,clipBehavior:Clip.antiAlias,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16)),child:InkWell(onTap:()=>_detail(book),child:Padding(padding:const EdgeInsets.all(10),child:Column(children:[
   Container(width:double.infinity,padding:const EdgeInsets.symmetric(vertical:8),decoration:BoxDecoration(color:context.palette.background,borderRadius:BorderRadius.circular(12)),child:Center(child:_cover(book,color,large:true))),const SizedBox(height:8),
   Expanded(child:Align(alignment:Alignment.topCenter,child:Text(book['title'].toString(),textAlign:TextAlign.center,maxLines:3,overflow:TextOverflow.ellipsis,style: TextStyle(fontSize:13,fontWeight:FontWeight.w700,color:context.palette.primary)))),
   Text(_status(p['status']?.toString()),maxLines:1,style:TextStyle(fontSize:11,color:p['status']=='COMPLETED'?Colors.green:context.palette.accentInk,fontWeight:FontWeight.w600)),
  ]))));
 }
 Widget _stat(String title,String value)=>Expanded(child:Column(children:[Text(value,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:19)),Text(title,style:const TextStyle(color:Colors.white70,fontSize:12))]));
 Widget _bookTile(Map<String,dynamic> book,int index,String section){
  final p=_map(book['progress']),color=_colors[index%_colors.length];
  final done=p['status']=='COMPLETED';
  final total=_int(book['units']),units=_int(p['completedUnits']);
  return Card(key:ValueKey('$section-${book['key']}'),color:Colors.white,margin:const EdgeInsets.symmetric(vertical:7),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18)),child:InkWell(borderRadius:BorderRadius.circular(18),onTap:()=>_detail(book),child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[
      _cover(book,color),
      const SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text(book['title'].toString(),style: TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:context.palette.primary)),
       const SizedBox(height:5),Text(_status(p['status']?.toString()),style:TextStyle(color:done?Colors.green:context.palette.accentInk,fontWeight:FontWeight.w600)),
       if(p['position']!=null)Text(p['position'].toString(),maxLines:1,overflow:TextOverflow.ellipsis),
       if(total>0)...[const SizedBox(height:6),LinearProgressIndicator(value:done?1:(units/total).clamp(0.0,1.0).toDouble(),color:color,backgroundColor:color.withValues(alpha:.10)),Text('$units / $total ${book['unitLabel']}',style:const TextStyle(fontSize:12))],
       Text('${_int(book['totalMinutes'])} min recorded',style:const TextStyle(color:Colors.black54,fontSize:12))
      ])),const Icon(Icons.chevron_right)
    ]))));
 }
 Future<void> _detail(Map<String,dynamic> book,{bool resume=false}) async {
  await Navigator.push(context,MaterialPageRoute(builder:(_)=>BookDetailScreen(book:book,resumeOnOpen:resume)));
  // Progress saves already invalidate the catalogue; avoid redundant reload on return.
 }
}

Widget _cover(Map<String,dynamic> book,Color color,{bool large=false}){
 final key=book['key']?.toString()??'';
 final width=large?106.0:72.0,height=large?142.0:100.0;
 return Container(width:width,height:height,decoration:BoxDecoration(
   color:Colors.white,borderRadius:BorderRadius.circular(8),
   boxShadow:[BoxShadow(color:color.withValues(alpha:.18),blurRadius:9,offset:const Offset(2,4))]),
   child:ClipRRect(borderRadius:BorderRadius.circular(8),child:RegExp(r'^[a-z0-9]+$').hasMatch(key)
     ? Image.asset('assets/book_covers/$key.jpg',fit:BoxFit.contain,width:width,height:height,
         semanticLabel:'Cover of ${book['title']}',errorBuilder:(_,__,___)=>_placeholderCover(book,color,width,height))
     : _placeholderCover(book,color,width,height)));
}

Widget _placeholderCover(Map<String,dynamic> book,Color color,double width,double height)=>Container(width:width,height:height,padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(8)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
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


class VedabaseReader extends StatefulWidget {
 final String root,initial,title;
 final Future<void> Function(String url,String position) save;
 final Future<void> Function(String day,String tick) saveTick;
 const VedabaseReader({super.key,required this.root,required this.initial,required this.title,required this.save,required this.saveTick});
 @override State<VedabaseReader> createState()=>_VedabaseReaderState();
}
class _VedabaseReaderState extends State<VedabaseReader> with WidgetsBindingObserver {
 late final WebViewController controller;
 late final Widget webContent;
 final ValueNotifier<int> timerDisplay=ValueNotifier(0);
 int fontPercent=100;
 bool warmPaper=false;
 String? pending, saved;
 bool loading=true, failed=false, saving=false;
 Timer? debounce, urlPoll, readingTimer;
 bool foreground=true, manuallyPaused=false, syncingTime=false, timeError=false;
 int elapsedSeconds=0, consecutiveSeconds=0;
 DateTime? lastSample;
 final Map<String,String> unsynced={};
 String get timerLabel => '${(elapsedSeconds~/60).toString().padLeft(2,'0')}:${(elapsedSeconds%60).toString().padLeft(2,'0')}';
 bool get counting=>foreground&&!manuallyPaused&&!loading&&!pageError&&!exiting&&pending!=null;
 @override void didChangeAppLifecycleState(AppLifecycleState state){
  if(!mounted)return;
  setState((){foreground=state==AppLifecycleState.resumed;lastSample=null;});
  if(!foreground)unawaited(syncTime());
 }
 void countReading(){
  if(!mounted)return;
  final now=DateTime.now(), previous=lastSample;
  lastSample=now;
  if(!counting||previous==null||now.difference(previous).inMilliseconds>1800||now.isBefore(previous)){
   return;
  }
  {
   elapsedSeconds++;consecutiveSeconds++;
   if(consecutiveSeconds>=60){
    final utc=now.toUtc();
    final tick=DateTime.utc(utc.year,utc.month,utc.day,utc.hour,utc.minute).toIso8601String();
    unsynced[tick]=libraryDay(now);consecutiveSeconds=0;
   }
  }
  timerDisplay.value=elapsedSeconds;
  if(unsynced.isNotEmpty&&!syncingTime&&(elapsedSeconds%15==0||consecutiveSeconds==0))unawaited(syncTime());
 }
 Future<void> syncTime() async{
  if(syncingTime||unsynced.isEmpty)return;
  syncingTime=true;
  try{
   for(final entry in unsynced.entries.toList()){
    await widget.saveTick(entry.value,entry.key);
    unsynced.remove(entry.key);
   }
   if(mounted)setState(()=>timeError=false);
  }catch(_){if(mounted)setState(()=>timeError=true);}
  finally{syncingTime=false;}
 }
 Future<void> applyReadingStyle() async {
  try {await controller.runJavaScript("document.documentElement.style.webkitTextSizeAdjust='$fontPercent%';document.body.style.backgroundColor='${warmPaper?'#fffcf2':''}';");}catch(_) {}
 }
 bool pageError=false, exiting=false;
 void observe(String? link){
  if(!mounted||link==null||!allowed(link))return;
  final clean=Uri.parse(link).removeFragment().toString();
  if(clean==pending)return;
  pending=clean;
  debounce?.cancel();
  debounce=Timer(const Duration(milliseconds:350),()=>unawaited(persist()));
 }
 Future<void> captureUrl() async {try{observe(await controller.currentUrl());}catch(_) {}}
 Future<void> exitReader() async {
  if(exiting)return;
  exiting=true;
  await syncTime();
  while(syncingTime&&mounted){await Future<void>.delayed(const Duration(milliseconds:100));}
  if(unsynced.isNotEmpty){if(mounted)setState(()=>timeError=true);exiting=false;return;}
  await captureUrl(); debounce?.cancel();
  while(saving&&mounted){await Future<void>.delayed(const Duration(milliseconds:100));}
  await persist();
  if(!mounted)return;
  if(pending==saved||pending==null){Navigator.pop(context);}
  else {setState(()=>failed=true);}
  exiting=false;
 }
 bool allowed(String value){
  final u=Uri.tryParse(value),r=Uri.parse(widget.root);
  return u!=null&&u.scheme=='https'&&u.host==r.host&&u.port==443&&u.userInfo.isEmpty&&(u.path==r.path.substring(0,r.path.length-1)||u.path.startsWith(r.path));
 }
 String position(String value){
  final path=Uri.parse(value).pathSegments.where((x)=>x.isNotEmpty).skip(3).toList();
  if(path.isEmpty)return 'Book contents';
  final key=Uri.parse(widget.root).pathSegments[2];
  if(key=='bg'&&path.length>=2)return 'Chapter ${path[0]}, verse ${path[1]}';
  if(key=='sb'&&path.length>=3)return 'Canto ${path[0]}, chapter ${path[1]}, verse ${path[2]}';
  if(key=='cc'&&path.length>=3)return '${path[0]}, chapter ${path[1]}, verse ${path[2]}';
  if(key=='bg'&&path.length==1)return 'Chapter ${path[0]}';
  return path.join(' / ');
 }
 Future<void> persist() async {
  if(saving||pending==null||pending==saved)return;
  final url=pending!;
  if(mounted)setState(()=>saving=true);
  try { await widget.save(url,position(url)); saved=url; if(mounted)setState(()=>failed=false); }
  catch(_) {if(mounted)setState(()=>failed=true);}
  finally {if(mounted)setState(()=>saving=false);}
  if(pending!=url&&mounted&&!exiting)unawaited(persist());
 }
 @override void initState(){
  super.initState();
  WidgetsBinding.instance.addObserver(this);
  foreground=WidgetsBinding.instance.lifecycleState==null||WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed;
  readingTimer=Timer.periodic(const Duration(seconds:1),(_)=>countReading());
  controller=WebViewController()
   ..setBackgroundColor(Colors.white)
   ..setJavaScriptMode(JavaScriptMode.unrestricted)
   ..setNavigationDelegate(NavigationDelegate(
    onNavigationRequest:(r)=>r.isMainFrame&&!allowed(r.url)?NavigationDecision.prevent:NavigationDecision.navigate,
    onPageStarted:(_){if(mounted)setState((){loading=true;pageError=false;});},
    onUrlChange:(change)=>observe(change.url),
    onProgress:(progress){if(progress>=95&&mounted){setState(()=>loading=false);unawaited(captureUrl());}},
    onWebResourceError:(error){if(error.isForMainFrame==true&&mounted)setState((){loading=false;pageError=true;});},
    onPageFinished:(url){if(!mounted)return;setState(()=>loading=false);observe(url);unawaited(captureUrl());unawaited(applyReadingStyle());},
   ))
   ..loadRequest(Uri.parse(allowed(widget.initial)?widget.initial:widget.root));
  webContent=WebViewWidget(controller:controller);
  urlPoll=Timer.periodic(const Duration(seconds:3),(_){if(foreground&&!loading&&!exiting)unawaited(captureUrl());});
 }
 @override void dispose(){WidgetsBinding.instance.removeObserver(this);readingTimer?.cancel();timerDisplay.dispose();debounce?.cancel();urlPoll?.cancel();super.dispose();}
 @override Widget build(BuildContext context)=>PopScope(
  canPop:false,
  onPopInvokedWithResult:(didPop,_) {if(!didPop)unawaited(exitReader());},
  child:Scaffold(backgroundColor:Colors.white,appBar:AppBar(
   leading:IconButton(tooltip:'Close reader',icon:const Icon(Icons.close),onPressed:exitReader),
   title:Text(widget.title,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:15,fontWeight:FontWeight.w700)),actions:[
   IconButton(tooltip:'Previous web page',onPressed:()async{if(await controller.canGoBack())await controller.goBack();},icon:const Icon(Icons.history)),
   PopupMenuButton<String>(tooltip:'Reader options',onSelected:(v) async {if(v=='reload'){await controller.reload();}else if(v=='contents'){await controller.loadRequest(Uri.parse(widget.root));}else if(v=='larger'){fontPercent=(fontPercent+10).clamp(80,150).toInt();await applyReadingStyle();}else if(v=='smaller'){fontPercent=(fontPercent-10).clamp(80,150).toInt();await applyReadingStyle();}else if(v=='paper'){warmPaper=!warmPaper;await applyReadingStyle();}},itemBuilder:(_)=>const [PopupMenuItem(value:'contents',child:Text('Book contents')),PopupMenuItem(value:'larger',child:Text('Larger text')),PopupMenuItem(value:'smaller',child:Text('Smaller text')),PopupMenuItem(value:'paper',child:Text('Toggle warm background')),PopupMenuItem(value:'reload',child:Text('Reload page'))]),
  ]),body:SafeArea(child:Column(children:[
   Material(color:context.palette.primarySoft,child:ListTile(dense:true,leading: Icon(Icons.timer_outlined,color:context.palette.primary),title:ValueListenableBuilder<int>(valueListenable:timerDisplay,builder:(_,value,__)=>Text(timerLabel,style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold))),subtitle:Text(counting?'Reading timer active':'Reading timer paused'),trailing:IconButton(tooltip:manuallyPaused?'Resume timer':'Pause timer',onPressed:()=>setState((){manuallyPaused=!manuallyPaused;lastSample=null;}),icon:Icon(manuallyPaused?Icons.play_arrow:Icons.pause)))),
   if(timeError)Wrap(children:[TextButton(onPressed:syncTime,child:const Text('Retry reading-time sync')),TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Exit without unsaved time'))]),
   if(loading) LinearProgressIndicator(color:context.palette.primary),
   if(pageError)TextButton(onPressed:()=>controller.reload(),child:const Text('Page could not load — retry')),
   Expanded(child:webContent),
   if(failed)Wrap(children:[TextButton(onPressed:persist,child:const Text('Retry bookmark')),TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Exit without saving'))]),
   Padding(padding:const EdgeInsets.all(8),child:Text(saving?'Saving bookmark…':failed?'Bookmark not saved':saved==null?'Vedabase · loading reading location':'Saved: ${position(saved!)}',style:const TextStyle(fontSize:12))),
  ]))));
}

class BookDetailScreen extends ConsumerStatefulWidget{
 final Map<String,dynamic> book;
 final bool resumeOnOpen;
 const BookDetailScreen({super.key,required this.book,this.resumeOnOpen=false});
 @override ConsumerState<BookDetailScreen> createState()=>_BookDetailScreenState();
}
class _BookDetailScreenState extends ConsumerState<BookDetailScreen>{
 late String status,day;
 late TextEditingController position,units,bookmark,minutes;
 bool busy=false,loadingDate=false,manual=false;
 Map<String,dynamic> get book=>widget.book;
 String get bookKey=>book['key'].toString();
 String get url=>book['url'].toString();
 @override void initState(){
  super.initState(); final p=_map(book['progress']);
  status=p['status']?.toString()??'NOT_STARTED';day=libraryDay(DateTime.now());
  position=TextEditingController(text:p['position']?.toString()??'');
  units=TextEditingController(text:p['completedUnits']?.toString()??'');
  bookmark=TextEditingController(text:p['bookmarkUrl']?.toString()??'');
  minutes=TextEditingController(text:_int(book['physicalMinutesToday']??book['minutesToday']).toString());
  if(widget.resumeOnOpen)WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted)_read();});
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
   setState((){day=next;minutes.text=_int(item['physicalMinutesToday']??item['minutesToday']).toString();});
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
   await api.put('/library/$bookKey/entry',data:{'status':status,'position':position.text.trim(),'completedUnits':count,'bookmarkUrl':bookmark.text.trim(),'entryDate':day,'minutes':time,'physicalOnly':true});
   ref.invalidate(libraryProvider(day));ref.invalidate(libraryProvider(libraryDay(DateTime.now())));
   ref.invalidate(libraryMinutesProvider(day));ref.invalidate(sadhanaEntryForDateProvider(day));
   ref.invalidate(sadhanaTodayEntryProvider);ref.invalidate(sadhanaHistoryProvider);ref.invalidate(dashboardProvider);
   _notify(status=='COMPLETED'?'Book completed. Wonderful progress!':'Reading progress saved.');
   if(mounted&&status=='COMPLETED'){
    await showDialog<void>(context:context,builder:(context)=>AlertDialog(content:Column(mainAxisSize:MainAxisSize.min,children:[
      TweenAnimationBuilder<double>(tween:Tween(begin:.5,end:1),duration:Duration(milliseconds:MediaQuery.disableAnimationsOf(context)?0:550),curve:Curves.easeOutBack,builder:(_,value,child)=>Transform.scale(scale:value,child:child),child: Icon(Icons.local_florist_rounded,color:context.palette.accentInk,size:76)),
      const SizedBox(height:16),const Text('Book completed',style:TextStyle(fontWeight:FontWeight.w800,fontSize:22)),const Text('Every page is a step in devotional study.',textAlign:TextAlign.center)
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Hare Krishna'))]));
   }
  }catch(e){_notify('Unable to save reading progress. Please retry. Saving again replaces the daily total.');}finally{if(mounted)setState(()=>busy=false);}
 }

 Future<void> _read() async {
  final api=ref.read(apiServiceProvider).dio;
  final root=url;
  final initial=_validLink(bookmark.text.trim())&&bookmark.text.trim().isNotEmpty?bookmark.text.trim():root;
  await Navigator.push(context,MaterialPageRoute(builder:(_)=>VedabaseReader(root:root,initial:initial,title:book['title'].toString(),saveTick:(tickDay,tick) async{
   await api.put('/library/$bookKey/tick',data:{'entryDate':tickDay,'tickAt':tick});
   if(mounted){ref.invalidate(libraryMinutesProvider(tickDay));}
  },save:(link,label) async{
   final next=status=='COMPLETED'?'COMPLETED':'READING';
   debugPrint('Library bookmark saving: $bookKey');
   await api.put('/library/$bookKey/progress',data:{'status':next,'position':label,'completedUnits':int.tryParse(units.text.trim()),'bookmarkUrl':link});
   if(mounted){setState((){status=next;position.text=label;bookmark.text=link;});}
  })));
  if(mounted){ref.invalidate(libraryProvider(day));ref.invalidate(libraryProvider(libraryDay(DateTime.now())));ref.invalidate(sadhanaEntryForDateProvider(day));ref.invalidate(sadhanaTodayEntryProvider);ref.invalidate(sadhanaHistoryProvider);ref.invalidate(dashboardProvider);}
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
  return Scaffold(backgroundColor:context.palette.background,appBar:AppBar(title:const Text('Book details'),actions:[IconButton(tooltip:'Reading history',onPressed:busy?null:_history,icon:const Icon(Icons.history_rounded))]),body:ListView(padding:const EdgeInsets.all(16),children:[
   Row(children:[_cover(book,_colors[0],large:true),const SizedBox(width:18),Expanded(child:Text(book['title'].toString(),style: TextStyle(fontSize:23,fontWeight:FontWeight.w900,color:context.palette.primary)))]),
   const SizedBox(height:18),FilledButton.icon(style:FilledButton.styleFrom(backgroundColor:context.palette.primary,foregroundColor:Colors.white),onPressed:busy?null:_read,icon:const Icon(Icons.menu_book_rounded),label:const Text('Read / continue reading')),
   const Text('Read on the official Vedabase website. Your last visited page is saved automatically.',textAlign:TextAlign.center,style:TextStyle(fontSize:12,color:Colors.black54)),
   const SizedBox(height:20),const Text('Reading status',style:TextStyle(fontWeight:FontWeight.w800,fontSize:18)),
   Wrap(spacing:8,children:['NOT_STARTED','READING','COMPLETED'].map((v)=>ChoiceChip(label:Text(_status(v)),selected:status==v,onSelected:busy?null:(_)=>setState((){status=v;if(v=='COMPLETED'&&total>0)units.text='$total';if(v=='NOT_STARTED')units.text='0';}))).toList()),
   const SizedBox(height:12),ListTile(contentPadding:EdgeInsets.zero,leading: Icon(Icons.bookmark_outline,color:context.palette.primary),title:const Text('Last reading location'),subtitle:Text(position.text.isEmpty?'Not yet recorded':position.text),trailing:IconButton(tooltip:'Edit manually',onPressed:()=>setState(()=>manual=!manual),icon:Icon(manual?Icons.expand_less:Icons.edit_outlined))),
   if(manual) TextField(controller:position,enabled:!busy,maxLength:200,decoration:const InputDecoration(labelText:'Current chapter / verse',hintText:'e.g. Chapter 4, verse 8',border:OutlineInputBorder())),
   TextField(controller:units,enabled:!busy,onChanged:(_)=>setState((){}),inputFormatters:[FilteringTextInputFormatter.digitsOnly],keyboardType:TextInputType.number,decoration:InputDecoration(labelText:'Completed ${book['unitLabel']}',helperText:total>0?'Out of $total':'Optional',border:const OutlineInputBorder())),
   const SizedBox(height:12),if(total>0)TweenAnimationBuilder<double>(tween:Tween(end:progress),duration:Duration(milliseconds:MediaQuery.disableAnimationsOf(context)?0:400),builder:(_,value,__)=>LinearProgressIndicator(value:value)),
   const SizedBox(height:18),if(manual) TextField(controller:bookmark,enabled:!busy,maxLength:500,keyboardType:TextInputType.url,decoration:const InputDecoration(labelText:'Saved reading link (optional)',hintText:'Paste a Vedabase chapter or verse link',border:OutlineInputBorder())),
   const SizedBox(height:16),ref.watch(libraryProvider(day)).when(data:(books){final item=books.firstWhere((b)=>b['key']==bookKey,orElse:()=>book);return ListTile(contentPadding:EdgeInsets.zero,leading: Icon(Icons.timer_outlined,color:context.palette.primary),title:Text('Automatic reading: ${_int(item['automaticMinutesToday'])} min'),subtitle:Text('Total recorded: ${_int(item['minutesToday'])} min'));},loading:()=>const SizedBox.shrink(),error:(_,__)=>const SizedBox.shrink()),const Text('Log reading time',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
   ListTile(contentPadding:EdgeInsets.zero,title:Text(day),trailing:const Icon(Icons.calendar_month),onTap:busy||loadingDate?null:_chooseDay),
   if(loadingDate)const LinearProgressIndicator(),
   TextField(controller:minutes,enabled:!busy&&!loadingDate,keyboardType:TextInputType.number,inputFormatters:[FilteringTextInputFormatter.digitsOnly],decoration:const InputDecoration(labelText:'Physical book reading (minutes)',helperText:'Automatic reading is added separately.',border:OutlineInputBorder())),
   const SizedBox(height:12), Text('Reading minutes are included in the combined Sadhana reading total. Do not enter the same minutes manually again.',style:TextStyle(color:context.palette.primary)),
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
