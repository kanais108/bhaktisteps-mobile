import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/event_model.dart';
import 'events_provider.dart';

String _icalEscape(String value) => value.replaceAll(r'\',r'\\')
    .replaceAll('\r\n',r'\n').replaceAll('\n',r'\n').replaceAll('\r',r'\n')
    .replaceAll(';',r'\;').replaceAll(',',r'\,');
String _icalDate(DateTime date)=>DateFormat("yyyyMMdd'T'HHmmss'Z'").format(date.toUtc());

String eventCalendarText(EventModel e,{DateTime? stamp}){
  // Never put private meeting credentials or programme descriptions in an exported file.
  return [
    'BEGIN:VCALENDAR','VERSION:2.0','PRODID:-//Bhakti Steps//Events//EN',
    'CALSCALE:GREGORIAN','BEGIN:VEVENT',
    'UID:${_icalEscape(e.id)}@bhaktisteps',
    'DTSTAMP:${_icalDate(stamp??DateTime.now())}',
    'DTSTART:${_icalDate(e.startsAt)}','DTEND:${_icalDate(e.endsAt)}',
    'SUMMARY:${_icalEscape(e.title)}',
    if(e.locationName?.trim().isNotEmpty==true)'LOCATION:${_icalEscape(e.locationName!)}',
    'END:VEVENT','END:VCALENDAR','',
  ].join('\r\n');
}

class EventActions extends ConsumerStatefulWidget{
  final EventModel event;
  const EventActions({super.key,required this.event});
  @override ConsumerState<EventActions> createState()=>_EventActionsState();
}
class _EventActionsState extends ConsumerState<EventActions>{
  bool busy=false;
  String? status;
  EventModel get e=>widget.event;
  String get invitation=>[
    'Hare Krishna!','Join us for ${e.title}',
    DateFormat('EEEE, d MMM yyyy • h:mm a').format(e.startsAt.toLocal())+' (${e.startsAt.toLocal().timeZoneName})',
    if(e.locationName?.trim().isNotEmpty==true)e.locationName!,
    'See programme details in Bhakti Steps.',
  ].join('\n');
  void message(String text){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
  Future<void> rsvp(String next)async{
    if(busy)return;
    setState(()=>busy=true);
    try{
      await ref.read(eventsServiceProvider).setRsvp(e.id,next);
      if(mounted){
        setState(()=>status=next);
        ref.invalidate(eventsProvider);
        message(next=='none'?'RSVP removed.':'Your RSVP has been saved.');
      }
    }catch(_){message('Unable to save RSVP. Please refresh and retry.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> open(Uri uri)async{
    try{
      if(!await launchUrl(uri,mode:LaunchMode.externalApplication))message('Unable to open this link.');
    }catch(_){message('Unable to open this link.');}
  }
  Future<void> calendarFile()async{
    try{
      final dir=await getTemporaryDirectory();
      final safe=e.id.replaceAll(RegExp('[^a-zA-Z0-9-]'),'');
      final file=File('${dir.path}/bhakti-steps-$safe.ics');
      await file.writeAsString(eventCalendarText(e));
      final result=await OpenFilex.open(file.path,type:'text/calendar',uti:'com.apple.ical.ics');
      if(result.type!=ResultType.done)message('No calendar-file handler available. Try Google Calendar instead.');
    }catch(_){message('Unable to export calendar file.');}
  }
  @override Widget build(BuildContext context){
    final current=status??e.rsvpStatus;
    final upcoming=e.isActive&&e.endsAt.isAfter(DateTime.now());
    final meeting=Uri.tryParse(e.meetingUrl??'');
    final safeMeeting=meeting!=null&&meeting.scheme=='https'&&meeting.host.isNotEmpty&&meeting.userInfo.isEmpty;
    return Card(color:Colors.white,child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Programme actions',style:TextStyle(fontWeight:FontWeight.w800,fontSize:18,color:Color(0xFF1E293B))),
      const SizedBox(height:10),
      if(e.supportsRsvp&&upcoming)...[
        Text(current=='going'?'Your RSVP: Going':current=='interested'?'Your RSVP: Interested':'Will you be joining?',style:const TextStyle(fontWeight:FontWeight.w700,color:Color(0xFF334155))),
        const SizedBox(height:8),
        Wrap(spacing:8,runSpacing:8,children:[
          FilledButton.tonalIcon(onPressed:busy?null:()=>rsvp('going'),icon:Icon(current=='going'?Icons.check_circle:Icons.event_available),label:const Text('Going')),
          OutlinedButton.icon(onPressed:busy?null:()=>rsvp('interested'),icon:Icon(current=='interested'?Icons.favorite:Icons.favorite_border),label:const Text('Interested')),
          if(current=='going'||current=='interested')TextButton(onPressed:busy?null:()=>rsvp('none'),child:const Text('Remove RSVP')),
        ]),
        const Text('An RSVP indicates interest or intention; actual attendance is recorded separately.',style:TextStyle(fontSize:12,color:Color(0xFF475569))),
        const Divider(height:26),
      ],
      if(upcoming&&meeting!=null&&safeMeeting&&(e.eventMode=='online'||e.eventMode=='hybrid'))
        SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:()=>open(meeting),icon:const Icon(Icons.video_call_outlined),label:const Text('Join online programme'))),
      Wrap(spacing:8,runSpacing:8,children:[
        if(e.locationName?.trim().isNotEmpty==true&&e.eventMode!='online')
          OutlinedButton.icon(onPressed:()=>open(Uri.https('www.google.com','/maps/search/',{'api':'1','query':e.locationName!})),icon:const Icon(Icons.map_outlined),label:const Text('Venue map')),
        if(upcoming)OutlinedButton.icon(onPressed:calendarFile,icon:const Icon(Icons.event_outlined),label:const Text('Calendar file')),
        if(upcoming)OutlinedButton.icon(onPressed:()=>open(Uri.https('calendar.google.com','/calendar/render',{
          'action':'TEMPLATE','text':e.title,'dates':'${_icalDate(e.startsAt)}/${_icalDate(e.endsAt)}',
          if(e.locationName?.trim().isNotEmpty==true)'location':e.locationName!,
        })),icon:const Icon(Icons.calendar_month_outlined),label:const Text('Google Calendar')),
        if(upcoming&&e.groupId==null)...[
          OutlinedButton.icon(onPressed:()=>open(Uri.https('wa.me','/',{'text':invitation})),icon:const Icon(Icons.share_outlined),label:const Text('WhatsApp')),
          TextButton.icon(onPressed:()async{await Clipboard.setData(ClipboardData(text:invitation));message('Invitation copied.');},icon:const Icon(Icons.copy_outlined),label:const Text('Copy invitation')),
        ],
      ]),
    ])));
  }
}
