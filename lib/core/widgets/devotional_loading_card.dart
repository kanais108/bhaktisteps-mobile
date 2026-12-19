import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import '../constants/app_colors.dart';

/// A quiet, static placeholder avoids animation overhead on slower phones.
class DevotionalLoadingCard extends StatelessWidget {
  final String label;
  const DevotionalLoadingCard({super.key,required this.label});
  @override
  Widget build(BuildContext context)=>Card(child:Padding(
    padding:const EdgeInsets.all(16),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(label,style:const TextStyle(fontSize:13,color:AppColors.textSecondary)),
      const SizedBox(height:12),
      Row(children:[
        Container(width:48,height:48,decoration:BoxDecoration(color:context.palette.primarySoft,borderRadius:BorderRadius.circular(14))),
        const SizedBox(width:12),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Container(height:13,decoration:BoxDecoration(color:context.palette.primarySoft,borderRadius:BorderRadius.circular(6))),
          const SizedBox(height:10),
          FractionallySizedBox(widthFactor:.65,child:Container(height:10,decoration:BoxDecoration(color:context.palette.primarySoft,borderRadius:BorderRadius.circular(5)))),
        ])),
      ]),
    ]),
  ));
}
