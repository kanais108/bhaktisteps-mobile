import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/devotional_motion.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

bool isVaniAudio(Uri u) => u.scheme=='https' && u.userInfo.isEmpty && (['vanisource.org','vanimedia.org','vanipedia.org','vaniquotes.org','prabhupadavani.org','prabhupada.io','prabhupadabooks.com','krishna.com','iskcondesiretree.com'].any((h)=>u.host==h||u.host.endsWith('.$h'))) && RegExp(r'\.(mp3|m4a|ogg|wav|aac)$',caseSensitive:false).hasMatch(u.path);

class NativeVaniPlayer extends StatefulWidget {
 final Uri uri;
 final String title, userId;
 const NativeVaniPlayer({super.key,required this.uri,required this.title,required this.userId});
 @override State<NativeVaniPlayer> createState()=>_NativeVaniPlayerState();
}
class _NativeVaniPlayerState extends State<NativeVaniPlayer>{
 final player=AudioPlayer();
 Timer? timer;
 bool loading=true, failed=false, favourite=false;
 int heard=0;
 DateTime? previous;
 String get key=>'vani.${widget.userId}.${widget.uri}';
 Future<void> load() async{
  if(!mounted)return;
  setState((){loading=true;failed=false;});
  try{
   if(!isVaniAudio(widget.uri))throw StateError('Unsupported audio source');
   final prefs=await SharedPreferences.getInstance();
   await player.setAudioSource(AudioSource.uri(widget.uri,tag:MediaItem(id:widget.uri.toString(),title:widget.title,artist:'Srila Prabhupada')));
   final ms=prefs.getInt('$key.position')??0;
   if(ms>0&&ms<(player.duration?.inMilliseconds??0))await player.seek(Duration(milliseconds:ms));
   if(mounted)setState(()=>favourite=prefs.getBool('$key.favourite')??false);
  }catch(_){if(mounted)setState(()=>failed=true);}
  finally{if(mounted)setState(()=>loading=false);}
 }
 @override void initState(){super.initState();unawaited(load());timer=Timer.periodic(const Duration(seconds:1),(_){
  final now=DateTime.now(),last=previous;previous=now;
  if(last!=null&&now.difference(last).inMilliseconds<1800&&player.playing&&player.processingState==ProcessingState.ready){
   heard++;if(mounted)setState((){});
   if(heard==1||heard%15==0)unawaited(save());
  }
 });}
 Future<void> save()async{
  final prefs=await SharedPreferences.getInstance();
  await prefs.setInt('$key.position',player.position.inMilliseconds);
  await prefs.setInt('$key.sessionSeconds',heard);
  if(heard>0){await prefs.setInt('$key.lastPlayed',DateTime.now().millisecondsSinceEpoch);await prefs.setString('$key.title',widget.title);}
 }
 @override void dispose(){timer?.cancel();final ms=player.position.inMilliseconds;final k=key;final seconds=heard;final title=widget.title;unawaited(SharedPreferences.getInstance().then((p)async{await p.setInt('$k.position',ms);if(seconds>0){await p.setInt('$k.lastPlayed',DateTime.now().millisecondsSinceEpoch);await p.setString('$k.title',title);await p.setInt('$k.sessionSeconds',seconds);}}));unawaited(player.dispose());super.dispose();}
 String stamp(Duration d)=>'${d.inMinutes}:${(d.inSeconds%60).toString().padLeft(2,'0')}';
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:context.palette.background,appBar:AppBar(title:const Text('Prabhupada Vani')),body:SafeArea(child:ListView(padding:const EdgeInsets.all(22),children:[
   DevotionalReveal(child:ClipRRect(borderRadius:BorderRadius.circular(26),child:Container(
     height:240,color:context.palette.primaryDark,padding:const EdgeInsets.all(12),
     child:Image.asset('assets/images/prabhupada_bg.png',fit:BoxFit.contain,semanticLabel:'Srila Prabhupada',
       errorBuilder:(_,__,___)=>const Icon(Icons.headphones_rounded,size:100,color:Colors.white))))),
   const SizedBox(height:18),
  Text(widget.title,textAlign:TextAlign.center,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:Color(0xFF1E293B))),
  const Text('Srila Prabhupada',textAlign:TextAlign.center),
  if(loading)const LinearProgressIndicator(),
  if(failed)TextButton(onPressed:load,child:const Text('Audio unavailable — retry')),
  if(!loading&&!failed)...[
   StreamBuilder<Duration>(stream:player.positionStream,builder:(context,snapshot){
    final pos=snapshot.data??Duration.zero,duration=player.duration??Duration.zero,max=duration.inMilliseconds.toDouble();
    return Column(children:[Slider(value:pos.inMilliseconds.toDouble().clamp(0.0,max>0?max:1.0).toDouble(),max:max>0?max:1.0,onChanged:max>0?(v)=>player.seek(Duration(milliseconds:v.toInt())):null),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(stamp(pos)),Text(stamp(duration))])]);
   }),
   StreamBuilder<PlayerState>(stream:player.playerStateStream,builder:(context,snapshot){
    final state=snapshot.data;
    final buffering=state?.processingState==ProcessingState.loading||state?.processingState==ProcessingState.buffering;
    return Row(mainAxisAlignment:MainAxisAlignment.center,children:[
     IconButton(tooltip:'Back 15 seconds',onPressed:()=>player.seek(Duration(seconds:(player.position.inSeconds-15).clamp(0,999999).toInt())),icon:const Icon(Icons.replay_rounded)),
     if(buffering)const CircularProgressIndicator() else IconButton(iconSize:65,tooltip:player.playing?'Pause':'Play',onPressed:()async{if(player.playing){await player.pause();await save();}else{if(player.processingState==ProcessingState.completed)await player.seek(Duration.zero);unawaited(player.play());}},icon:AnimatedSwitcher(duration:devotionalMotionDuration(context),child:Icon(player.playing?Icons.pause_circle_filled:Icons.play_circle_fill,key:ValueKey(player.playing),color:context.palette.primary))),
     IconButton(tooltip:'Forward 15 seconds',onPressed:()=>player.seek(player.position+const Duration(seconds:15)),icon:const Icon(Icons.fast_forward_rounded)),
    ]);
   }),
   Row(mainAxisAlignment:MainAxisAlignment.center,children:[
    IconButton(tooltip:'Favourite',onPressed:()async{final p=await SharedPreferences.getInstance();final next=!favourite;await p.setString('$key.title',widget.title);await p.setBool('$key.favourite',next);if(mounted)setState(()=>favourite=next);},icon:Icon(favourite?Icons.favorite:Icons.favorite_border)),
    StreamBuilder<double>(stream:player.speedStream,builder:(_,s)=>DropdownButton<double>(value:s.data??1.0,items:[0.75,1.0,1.25,1.5,2.0].map((v)=>DropdownMenuItem(value:v,child:Text('${v}x'))).toList(),onChanged:(v){if(v!=null)player.setSpeed(v);})),
   ]),
  ],
  const SizedBox(height:16),Card(child:ListTile(leading:const Icon(Icons.timer_outlined),title:Text('This session: ${stamp(Duration(seconds:heard))}',style:const TextStyle(fontWeight:FontWeight.w700)),subtitle:const Text('Actual playback time estimate. Sadhana synchronization is not enabled yet.'))),
  const Padding(padding:EdgeInsets.all(12),child:Text('Playback can continue while the phone is locked. Closing this player stops playback.')),
 ])));
}
