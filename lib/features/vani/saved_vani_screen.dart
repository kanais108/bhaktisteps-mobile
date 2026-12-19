import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'native_vani_player.dart';

class SavedVaniScreen extends StatefulWidget {
  final String userId;
  const SavedVaniScreen({super.key,required this.userId});
  @override
  State<SavedVaniScreen> createState()=>_SavedVaniScreenState();
}
class _SavedVaniScreenState extends State<SavedVaniScreen>{
  late Future<List<_SavedRecording>> records=_load();
  String filter='Favourites';
  String search='';
  Future<List<_SavedRecording>> _load()async{
    final prefs=await SharedPreferences.getInstance();
    final prefix='vani.${widget.userId}.';
    final urls=<String>{};
    for(final key in prefs.getKeys()){
      if(!key.startsWith(prefix))continue;
      for(final suffix in ['.favourite','.lastPlayed','.position']){
        if(key.endsWith(suffix)){urls.add(key.substring(prefix.length,key.length-suffix.length));break;}
      }
    }
    final result=<_SavedRecording>[];
    for(final url in urls){
      final uri=Uri.tryParse(url);
      if(uri==null||!isVaniAudio(uri))continue;
      final k=prefix+url;
      final favourite=prefs.getBool('$k.favourite')??false;
      final last=prefs.getInt('$k.lastPlayed')??0;
      final position=prefs.getInt('$k.position')??0;
      if(!favourite&&last==0&&position==0)continue;
      result.add(_SavedRecording(uri,prefs.getString('$k.title')??uri.pathSegments.last,favourite,last,position));
    }
    result.sort((a,b)=>b.lastPlayed.compareTo(a.lastPlayed));
    return result;
  }
  void _refresh(){setState(()=>records=_load());}
  @override
  Widget build(BuildContext context)=>Scaffold(
    backgroundColor:context.palette.background,
    appBar:AppBar(title:const Text('My Vani'),actions:[IconButton(onPressed:_refresh,icon:const Icon(Icons.refresh),tooltip:'Refresh')]),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
       Text('Your saved recordings',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:context.palette.primary)),
      const SizedBox(height:8),
      const Text('Favourites and recently played audio on this device.'),
      const SizedBox(height:12),
      TextField(onChanged:(v)=>setState(()=>search=v.trim().toLowerCase()),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search saved recordings')),
      const SizedBox(height:8),
      Wrap(spacing:8,children:['Favourites','Recently played'].map((v)=>ChoiceChip(label:Text(v),selected:filter==v,onSelected:(_)=>setState(()=>filter=v))).toList()),
      FutureBuilder<List<_SavedRecording>>(future:records,builder:(context,snapshot){
        if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
        if(snapshot.hasError)return TextButton(onPressed:_refresh,child:const Text('Unable to load saved recordings. Retry'));
        final rows=(snapshot.data??<_SavedRecording>[]).where((r)=>(filter=='Favourites'?r.favourite:r.lastPlayed>0||r.position>0)&&r.title.toLowerCase().contains(search)).toList();
        if(rows.isEmpty)return const Padding(padding:EdgeInsets.all(16),child:Text('No recordings here yet. Open an audio recording in Prabhupada Vani to get started.'));
        return Column(children:rows.map((r)=>Card(child:ListTile(
          leading:Icon(r.favourite?Icons.favorite:Icons.history,color:context.palette.primary),
          title:Text(r.title),
          subtitle:Text([
            if(r.lastPlayed>0)DateFormat('d MMM yyyy, h:mm a').format(DateTime.fromMillisecondsSinceEpoch(r.lastPlayed)),
            if(r.position>0)'Resume at ${Duration(milliseconds:r.position).inMinutes} min',
          ].join('\n')),
          trailing:const Icon(Icons.play_circle_outline),
          onTap:()async{
            await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>NativeVaniPlayer(uri:r.uri,title:r.title,userId:widget.userId)));
            if(mounted)_refresh();
          },
        ))).toList());
      }),
    ])),
  );
}
class _SavedRecording{
  final Uri uri;
  final String title;
  final bool favourite;
  final int lastPlayed,position;
  const _SavedRecording(this.uri,this.title,this.favourite,this.lastPlayed,this.position);
}
