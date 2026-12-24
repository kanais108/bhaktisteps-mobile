import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/devotional_motion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/devotional_loading_card.dart';
import '../../navigation/app_router.dart';
import '../sadhana/sadhana_today_provider.dart';
import '../sadhana/sadhana_history_provider.dart';
import 'package:intl/intl.dart';

/// Presentation-only summary of saved practices. No invented targets or hearing time.
class HomeSadhanaCard extends ConsumerWidget {
  const HomeSadhanaCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day=DateTime.now().toIso8601String().split('T').first;
    final entry=ref.watch(sadhanaEntryForDateProvider(day));
    final library=ref.watch(libraryMinutesProvider(day));
    final history=ref.watch(sadhanaHistoryProvider);
    return entry.when(
      loading:()=>const DevotionalLoadingCard(label:'Loading today’s sadhana'),
      error:(_,__)=>Card(child:ListTile(
        leading: Icon(Icons.self_improvement_rounded,color:context.palette.primary),
        title:const Text('Today’s sadhana'),
        subtitle:const Text('Unable to load your saved practice.'),
        trailing:IconButton(tooltip:'Retry',icon:const Icon(Icons.refresh),onPressed:(){
          ref.invalidate(sadhanaEntryForDateProvider(day));
          ref.invalidate(libraryMinutesProvider(day));
        }),
      )),
      data:(saved)=>DevotionalReveal(child:SavedSadhanaSummary(
        entry:saved,libraryMinutes:library.asData?.value,
        recordedDays:history.asData?.value,
        today:DateTime.now(),
        onOpen:()=>MainScreen.of(context)?.goToTab(AppTab.sadhana),
      )),
    );
  }
}

class SavedSadhanaSummary extends StatelessWidget {
  final Map<String,dynamic>? entry;
  final int? libraryMinutes;
  final VoidCallback onOpen;
  final List<dynamic>? recordedDays;
  final DateTime? today;
  const SavedSadhanaSummary({super.key,required this.entry,required this.libraryMinutes,required this.onOpen,this.recordedDays,this.today});

  int? _number(String field){
    final value=entry?[field];
    return value is num&&value.isFinite&&value>=0?value.toInt():null;
  }

  @override
  Widget build(BuildContext context) {
    final rounds=_number('japaRounds'),target=_number('japaTarget');
    final manual=_number('readingMinutes');
    // The server already returns totalReadingMinutes; never add library time twice.
    final reading=libraryMinutes!=null?(manual??0)+libraryMinutes!:
      _number('totalReadingMinutes')??manual;
    final hearingParts=['hearingPrabhupadaMinutes','hearingGuruMinutes','hearingOtherMinutes']
      .map(_number).whereType<int>().toList();
    final hearing=hearingParts.isEmpty?null:hearingParts.fold<int>(0,(sum,n)=>sum+n);
    final hasTarget=target!=null&&target>0&&rounds!=null;
    final progress=rounds!=null&&target!=null&&target>0?(rounds/target).clamp(0.0,1.0).toDouble():null;
    final submitted=entry!=null;
    final metrics=[
      _PracticeMetric(icon:Icons.self_improvement_rounded,label:'Chanting',
        value:hasTarget?'$rounds/$target':rounds?.toString()??'—',
        unit:'rounds',color:context.palette.primary,progress:progress,featured:true),
      _PracticeMetric(icon:Icons.menu_book_outlined,label:'Reading',
        value:reading?.toString()??'—',unit:'min',color:AppColors.success,compact:true),
      _PracticeMetric(icon:Icons.headphones_rounded,label:'Hearing',
        value:hearing?.toString()??'—',unit:'min',color:context.palette.primary,compact:true),
    ];
    return Card(margin:EdgeInsets.zero,child:InkWell(
      borderRadius:BorderRadius.circular(18),
      onTap:onOpen,
      child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
           Expanded(child:Text('Today’s sadhana',style:TextStyle(fontSize:17,fontWeight:FontWeight.w800,color:context.palette.primary))),
          Icon(submitted?Icons.check_circle_outline:Icons.edit_note_rounded,color:submitted?AppColors.success:context.palette.accentInk,size:22),
        ]),
        const SizedBox(height:5),
        Text(submitted?'Practice recorded':'Daily entry not submitted',style:TextStyle(fontSize:13,fontWeight:FontWeight.w600,color:submitted?AppColors.success:AppColors.textSecondary)),
        if(recordedDays!=null)...[
          const SizedBox(height:12),
          WeeklyPracticeStrip(today:today??DateTime.now(),history:recordedDays!,todaySubmitted:submitted),
        ],
        const SizedBox(height:14),
        LayoutBuilder(builder:(context,constraints){
          final stack=constraints.maxWidth<280||MediaQuery.textScalerOf(context).scale(14)>19;
          if(stack)return Column(children:metrics.map((metric)=>Padding(
            padding:const EdgeInsets.only(bottom:8),child:metric,
          )).toList());
          return IntrinsicHeight(child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Expanded(flex:5,child:metrics.first),
            const SizedBox(width:10),
            Expanded(flex:6,child:Column(children:[
              Expanded(child:metrics[1]),
              const SizedBox(height:10),
              Expanded(child:metrics[2]),
            ])),
          ]));
        }),
        const SizedBox(height:14),
        SizedBox(width:double.infinity,child:FilledButton.icon(
          onPressed:onOpen,
          icon:Icon(submitted?Icons.edit_note_rounded:Icons.add_rounded),
          label:Text(submitted?'Update Sadhana':'Record Sadhana'),
        )),
      ])),
    ));
  }
}

class _PracticeMetric extends StatelessWidget {
  final IconData icon;
  final String label,value,unit;
  final Color color;
  final double? progress;
  final bool compact, featured;
  const _PracticeMetric({required this.icon,required this.label,required this.value,required this.unit,required this.color,this.progress,this.compact=false,this.featured=false});

  @override
  Widget build(BuildContext context) {
    final background=featured?context.palette.primarySoft:label=='Reading'?context.palette.practiceTile:context.palette.secondaryTile;
    final detail=Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:compact?CrossAxisAlignment.start:CrossAxisAlignment.center,children:[
      Text(value,textAlign:compact?TextAlign.start:TextAlign.center,style:TextStyle(color:color,fontSize:featured?24:19,fontWeight:FontWeight.w800,letterSpacing:-.4)),
      Text(unit,style:const TextStyle(fontSize:11,color:AppColors.textSecondary)),
      const SizedBox(height:3),
      Text(label,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:AppColors.textPrimary)),
    ]);
    return Semantics(label:'$label: $value $unit',excludeSemantics:true,child:Container(
      width:double.infinity,
      constraints:BoxConstraints(minHeight:compact?88:0),
      padding:const EdgeInsets.symmetric(horizontal:9,vertical:12),
      decoration:BoxDecoration(color:background,borderRadius:BorderRadius.circular(17)),
      child:compact?Row(children:[
        Icon(icon,color:color,size:25),
        const SizedBox(width:9),
        Expanded(child:detail),
      ]):Column(mainAxisAlignment:MainAxisAlignment.center,children:[
        SizedBox(width:76,height:76,child:Stack(alignment:Alignment.center,children:[
          if(progress!=null)SizedBox.expand(child:TweenAnimationBuilder<double>(
            tween:Tween<double>(end:progress!),
            duration:devotionalMotionDuration(context,milliseconds:350),
            builder:(context,value,_)=>CircularProgressIndicator(value:value,strokeWidth:6,
              backgroundColor:color.withValues(alpha:.14),color:color,strokeCap:StrokeCap.round))),
          Icon(icon,color:color,size:32),
        ])),
        const SizedBox(height:6),
        detail,
      ]),
    ));
  }
}

/// Only uses dates returned by the saved history API. A future date is never
/// shown as missed; unavailable history is not rendered by the caller.
class WeeklyPracticeStrip extends StatelessWidget {
  const WeeklyPracticeStrip({super.key,required this.today,required this.history,required this.todaySubmitted});
  final DateTime today;
  final List<dynamic> history;
  final bool todaySubmitted;

  @override
  Widget build(BuildContext context) {
    final date=DateTime(today.year,today.month,today.day);
    final monday=DateTime(date.year,date.month,date.day-date.weekday+1);
    final saved=<String>{
      for(final row in history)
        if(row is Map && row['entryDate'] is String && DateTime.tryParse(row['entryDate'] as String)!=null)
          (row['entryDate'] as String).split('T').first,
      if(todaySubmitted) DateFormat('yyyy-MM-dd').format(date),
    };
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('This week',style:TextStyle(fontSize:12,fontWeight:FontWeight.w700)),
      const SizedBox(height:8),
      Row(children:List.generate(7,(i){
        final day=DateTime(monday.year,monday.month,monday.day+i);
        final key=DateFormat('yyyy-MM-dd').format(day);
        final future=day.isAfter(date);
        final isToday=day==date;
        final recorded=!future&&saved.contains(key);
        return Expanded(child:Semantics(
          label:'${DateFormat('EEEE, d MMMM').format(day)}: ${future?'Upcoming':recorded?'Recorded':'No entry shown'}',
          excludeSemantics:true,
          child:Column(children:[
            Text(DateFormat('EEE').format(day).substring(0,1),style:TextStyle(
              fontSize:11,color:isToday?context.palette.primary:AppColors.textSecondary,fontWeight:FontWeight.w700)),
            const SizedBox(height:4),
            AnimatedContainer(
              duration:devotionalMotionDuration(context),
              width:28,height:28,
              decoration:BoxDecoration(
                color:recorded?context.palette.primary:context.palette.background,
                shape:BoxShape.circle,
                border:isToday?Border.all(color:context.palette.primary,width:1.5):null),
              child:Center(child:recorded?const Icon(Icons.check,size:17,color:Colors.white):
                Text('${day.day}',style:TextStyle(fontSize:11,color:future?AppColors.textSecondary:context.palette.primary))),
            ),
          ]),
        ));
      })),
    ]);
  }
}
