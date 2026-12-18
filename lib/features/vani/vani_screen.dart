import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class VaniScreen extends StatelessWidget {
 const VaniScreen({super.key});
 static const sources=[
  ('Audio archive','Lectures, conversations, morning walks and songs','https://vanimedia.org/wiki/Audio'),
  ('Full lectures with audio','Browse recordings by year','https://vaniquotes.org/wiki/Vanisource_pages_with_full_audio'),
  ('Vanisource','Read transcripts and hear original recordings','https://vanisource.org/wiki/Main_Page'),
  ('Vanimedia','Explore devotional media and Nectar Drops','https://vanimedia.org/wiki/Main_Page'),
  ('Vaniquotes','Explore teachings by topic','https://vaniquotes.org/wiki/Main_Page'),
 ];
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:const Color(0xFFFFFCF6),appBar:AppBar(title:const Text('Srila Prabhupada Vani')),body:ListView(padding:const EdgeInsets.all(16),children:[
  Card(color:const Color(0xFF25416F),child:Padding(padding:const EdgeInsets.all(22),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.headphones,color:Colors.white,size:36),const SizedBox(height:12),const Text('Hear from Srila Prabhupada',style:TextStyle(color:Colors.white,fontSize:23,fontWeight:FontWeight.bold)),const SizedBox(height:8),const Text('Explore authentic recordings and transcripts from the official Vani websites.',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w500))]))),
  const SizedBox(height:16),
  ...sources.map((s)=>Card(child:ListTile(leading:const Icon(Icons.play_circle_outline,color:Color(0xFF25416F)),title:Text(s.$1),subtitle:Text(s.$2),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>_VaniBrowser(title:s.$1,url:s.$3)))))),
  const Padding(padding:EdgeInsets.all(12),child:Text('Audio is played by the source website. Background playback and automatic hearing tracking are not yet supported. Record hearing manually in Sadhana.',style:TextStyle(fontSize:12,color:Color(0xFF475569),fontWeight:FontWeight.w500))),
 ]));
}
class _VaniBrowser extends StatefulWidget{
 final String title,url;
 const _VaniBrowser({required this.title,required this.url});
 @override State<_VaniBrowser> createState()=>_VaniBrowserState();
}
class _VaniBrowserState extends State<_VaniBrowser>{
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
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.title),actions:[IconButton(tooltip:'Previous page',onPressed:()async{if(await controller.canGoBack())await controller.goBack();},icon:const Icon(Icons.history)),IconButton(tooltip:'Open original site',onPressed:()async{final u=Uri.tryParse(await controller.currentUrl()??widget.url);if(u!=null&&u.scheme=='https'&&hosts.contains(u.host))await launchUrl(u,mode:LaunchMode.externalApplication);},icon:const Icon(Icons.open_in_new))]),body:SafeArea(child:Column(children:[if(progress<100)LinearProgressIndicator(value:progress/100),if(error)TextButton(onPressed:()=>controller.reload(),child:const Text('Unable to load. Retry')),Expanded(child:WebViewWidget(controller:controller))])));
}
