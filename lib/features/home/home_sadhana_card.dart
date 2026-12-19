import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/devotional_loading_card.dart';
import '../../navigation/app_router.dart';
import '../sadhana/sadhana_today_provider.dart';

/// Presentation-only summary of saved practices. No invented targets or hearing time.
class HomeSadhanaCard extends ConsumerWidget {
  const HomeSadhanaCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day=DateTime.now().toIso8601String().split('T').first;
    final entry=ref.watch(sadhanaEntryForDateProvider(day));
    final library=ref.watch(libraryMinutesProvider(day));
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
      data:(saved)=>SavedSadhanaSummary(
        entry:saved,libraryMinutes:library.asData?.value,
        onOpen:()=>MainScreen.of(context)?.goToTab(AppTab.sadhana),
      ),
    );
  }
}

class SavedSadhanaSummary extends StatelessWidget {
  final Map<String,dynamic>? entry;
  final int? libraryMinutes;
  final VoidCallback onOpen;
  const SavedSadhanaSummary({super.key,required this.entry,required this.libraryMinutes,required this.onOpen});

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
        unit:'rounds',color:context.palette.accentInk,progress:progress),
      _PracticeMetric(icon:Icons.menu_book_outlined,label:'Reading',
        value:reading?.toString()??'—',unit:'min',color:AppColors.success),
      _PracticeMetric(icon:Icons.headphones_rounded,label:'Hearing',
        value:hearing?.toString()??'—',unit:'min',color:context.palette.primary),
    ];
    return Card(child:InkWell(
      borderRadius:BorderRadius.circular(18),
      onTap:onOpen,
      child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
           Expanded(child:Text('Today’s sadhana',style:TextStyle(fontSize:17,fontWeight:FontWeight.w800,color:context.palette.primary))),
          Icon(submitted?Icons.check_circle_outline:Icons.edit_note_rounded,color:submitted?AppColors.success:context.palette.accentInk,size:22),
        ]),
        const SizedBox(height:5),
        Text(submitted?'Practice recorded':'Daily entry not submitted',style:TextStyle(fontSize:13,fontWeight:FontWeight.w600,color:submitted?AppColors.success:AppColors.textSecondary)),
        const SizedBox(height:14),
        LayoutBuilder(builder:(context,constraints){
          final stack=constraints.maxWidth<280||MediaQuery.textScalerOf(context).scale(14)>19;
          if(stack)return Column(children:metrics.map((metric)=>Padding(
            padding:const EdgeInsets.only(bottom:8),child:metric,
          )).toList());
          return Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
            for(var i=0;i<metrics.length;i++)...[
              if(i>0)const SizedBox(width:8),
              Expanded(child:metrics[i]),
            ],
          ]);
        }),
        const SizedBox(height:8),
        const Divider(),
        Row(children:[
           Expanded(child:Text('View or update your practice',style:TextStyle(fontSize:13,fontWeight:FontWeight.w600,color:context.palette.primary))),
           Icon(Icons.chevron_right,color:context.palette.primary),
        ]),
      ])),
    ));
  }
}

class _PracticeMetric extends StatelessWidget {
  final IconData icon;
  final String label,value,unit;
  final Color color;
  final double? progress;
  const _PracticeMetric({required this.icon,required this.label,required this.value,required this.unit,required this.color,this.progress});
  @override
  Widget build(BuildContext context)=>Semantics(
    label:'$label: $value $unit',
    excludeSemantics:true,
    child:Container(
      width:double.infinity,
      padding:const EdgeInsets.symmetric(horizontal:5,vertical:10),
      decoration:BoxDecoration(color:color.withValues(alpha:.065),borderRadius:BorderRadius.circular(14)),
      child:Column(children:[
        SizedBox(width:50,height:50,child:Stack(alignment:Alignment.center,children:[
          if(progress!=null)CircularProgressIndicator(value:progress,strokeWidth:4,
            backgroundColor:color.withValues(alpha:.14),color:color),
          Icon(icon,color:color,size:24),
        ])),
        const SizedBox(height:5),
        Text(value,textAlign:TextAlign.center,style:TextStyle(color:color,fontSize:19,fontWeight:FontWeight.w800)),
        Text(unit,style:const TextStyle(fontSize:11,color:AppColors.textSecondary)),
        const SizedBox(height:5),
        Text(label,textAlign:TextAlign.center,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:AppColors.textPrimary)),
      ]),
    ),
  );
}
