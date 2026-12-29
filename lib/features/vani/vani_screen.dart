import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/devotional_motion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:convert';
import 'native_vani_player.dart';
import 'saved_vani_screen.dart';
import '../users/user_session_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class VaniScreen extends ConsumerWidget {
 const VaniScreen({super.key});
 static const sources=[
  ('Audio archive','Lectures, conversations, morning walks and songs','https://vanimedia.org/wiki/Audio'),
  ('Full lectures with audio','Browse recordings by year','https://vaniquotes.org/wiki/Vanisource_pages_with_full_audio'),
  ('Vanisource','Read transcripts and hear original recordings','https://vanisource.org/wiki/Main_Page'),
  ('Vanimedia','Explore devotional media and Nectar Drops','https://vanimedia.org/wiki/Main_Page'),
  ('Vaniquotes','Explore teachings by topic','https://vaniquotes.org/wiki/Main_Page'),
 ];
 @override Widget build(BuildContext context,WidgetRef ref)=>Scaffold(backgroundColor:context.palette.background,appBar:AppBar(title:const Text('Srila Prabhupada Vani')),body:ListView(padding:const EdgeInsets.all(16),children:[
  DevotionalReveal(child: Card(margin:EdgeInsets.zero,color:context.palette.primary,
    child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      ClipRRect(borderRadius:BorderRadius.circular(16),child:Container(
        height:180,width:double.infinity,color:context.palette.primaryDark,
        child:Image.asset('assets/images/prabhupada_bg.png',fit:BoxFit.contain,
          semanticLabel:'Srila Prabhupada',errorBuilder:(_,__,___)=>const Icon(Icons.headphones_rounded,color:Colors.white,size:72)))),
      const SizedBox(height:16),
      const Text('Hear from Srila Prabhupada',style:TextStyle(color:Colors.white,fontSize:24,fontWeight:FontWeight.w800)),
      const SizedBox(height:6),
      const Text('Original lectures, conversations and morning walks',style:TextStyle(color:Colors.white70)),
      const SizedBox(height:16),
      FilledButton.icon(style:FilledButton.styleFrom(backgroundColor:Colors.white,foregroundColor:context.palette.primary),
        onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>_VaniBrowser(title:sources.first.$1,url:sources.first.$3))),
        icon:const Icon(Icons.play_arrow_rounded),label:const Text('Browse audio archive')),
    ])))),
  const SizedBox(height:16),
  Card(child:ListTile(leading: Icon(Icons.favorite_outline,color:context.palette.primary),title:const Text('My Vani'),subtitle:const Text('Continue listening · Favourites'),trailing:const Icon(Icons.chevron_right),onTap:(){final user=ref.read(selectedUserProvider);if(user!=null)Navigator.push(context,MaterialPageRoute(builder:(_)=>SavedVaniScreen(userId:user.id)));})),
  const SizedBox(height:12),
   Padding(padding:EdgeInsets.only(bottom:8),child:Text('Explore the archives',style:TextStyle(fontSize:17,fontWeight:FontWeight.w800,color:context.palette.primary))),
  ...sources.skip(1).map((s)=>Card(margin:const EdgeInsets.only(bottom:9),child:ListTile(leading: Icon(Icons.play_circle_outline,color:context.palette.primary),title:Text(s.$1),subtitle:Text(s.$2),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>_VaniBrowser(title:s.$1,url:s.$3)))))),
  const Padding(padding:EdgeInsets.all(12),child:Text('Open an audio recording, then tap the headphones icon to use native playback when a supported audio link is available.',style:TextStyle(fontSize:12,color:Color(0xFF475569),fontWeight:FontWeight.w500))),
 ]));
}
class _VaniBrowser extends ConsumerStatefulWidget{
 final String title,url;
 const _VaniBrowser({required this.title,required this.url});
 @override ConsumerState<_VaniBrowser> createState()=>_VaniBrowserState();
}
class _VaniBrowserState extends ConsumerState<_VaniBrowser>{
 late final WebViewController controller;
 int progress=0;
 bool error=false;
 static const hosts={'vanimedia.org','vanisource.org','vaniquotes.org','vanipedia.org','www.vanimedia.org','www.vanisource.org','www.vaniquotes.org','www.vanipedia.org'};
 @override void initState(){
  super.initState();
  controller=WebViewController()..setBackgroundColor(Colors.white)..setJavaScriptMode(JavaScriptMode.unrestricted)..setNavigationDelegate(NavigationDelegate(
   onNavigationRequest:(r){final u=Uri.tryParse(r.url);return !r.isMainFrame||(u!=null&&u.scheme=='https'&&hosts.contains(u.host))?NavigationDecision.navigate:NavigationDecision.prevent;},
   onPageStarted:(_){if(mounted)setState(()=>error=false);},
   onProgress:(p){if(mounted)setState(()=>progress=p);},
   onWebResourceError:(e){if(mounted&&e.isForMainFrame==true)setState(()=>error=true);},
  ))..loadRequest(Uri.parse(widget.url));
 }
 Future<void> openAudio() async {
  try{
   final raw=await controller.runJavaScriptReturningResult("""JSON.stringify(Array.from(document.querySelectorAll('audio, audio source, a[href]')).map(e=>e.currentSrc||e.src||e.href).filter(Boolean))""");
   dynamic decoded=jsonDecode(raw.toString());
   if(decoded is String)decoded=jsonDecode(decoded);
   final links=(decoded as List).map((s)=>Uri.tryParse(s.toString())).whereType<Uri>().where(isVaniAudio).toSet().toList();
   if(!mounted)return;
   final user=ref.read(selectedUserProvider);
   if(user==null)return;
   if(links.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('No supported direct audio link found. Open an individual recording first.')));return;}
   final chosen=links.length==1?links.first:await showModalBottomSheet<Uri>(context:context,builder:(ctx)=>SafeArea(child:ListView(children:links.map((u)=>ListTile(title:Text(u.pathSegments.last),onTap:()=>Navigator.pop(ctx,u))).toList())));
   if(chosen==null||!mounted)return;
   await controller.runJavaScript("document.querySelectorAll('audio,video').forEach(e=>e.pause())");
   if(!mounted)return;
   await Navigator.push(context,MaterialPageRoute(builder:(_)=>NativeVaniPlayer(uri:chosen,title:chosen.pathSegments.last,userId:user.id)));
  }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Unable to discover native audio on this page.')));}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.title),actions:[IconButton(tooltip:'Open native audio player',onPressed:openAudio,icon:const Icon(Icons.headphones)),IconButton(tooltip:'Previous page',onPressed:()async{if(await controller.canGoBack())await controller.goBack();},icon:const Icon(Icons.history)),IconButton(tooltip:'Open original site',onPressed:()async{final u=Uri.tryParse(await controller.currentUrl()??widget.url);if(u!=null&&u.scheme=='https'&&hosts.contains(u.host))await launchUrl(u,mode:LaunchMode.externalApplication);},icon:const Icon(Icons.open_in_new))]),body:SafeArea(child:Column(children:[if(progress<100)LinearProgressIndicator(value:progress/100),if(error)TextButton(onPressed:()=>controller.reload(),child:const Text('Unable to load. Retry')),Expanded(child:WebViewWidget(controller:controller))])));
}
