import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';

/// A short, one-time Flutter intro; the existing native splash is unchanged.
class DevotionalIntro extends StatefulWidget {
  final Widget child;
  const DevotionalIntro({super.key,required this.child});
  @override State<DevotionalIntro> createState()=>_DevotionalIntroState();
}
class _DevotionalIntroState extends State<DevotionalIntro> with SingleTickerProviderStateMixin{
  late final AnimationController _controller;
  bool _started=false,_done=false;
  @override void initState(){
    super.initState();
    _controller=AnimationController(vsync:this,duration:const Duration(milliseconds:1250))
      ..addStatusListener((status){if(status==AnimationStatus.completed&&mounted)setState(()=>_done=true);});
  }
  @override void didChangeDependencies(){
    super.didChangeDependencies();
    if(_started)return;
    _started=true;
    if(MediaQuery.disableAnimationsOf(context)){_done=true;}else{_controller.forward();}
  }
  @override void dispose(){_controller.dispose();super.dispose();}
  @override Widget build(BuildContext context){
    if(_done)return widget.child;
    return Scaffold(backgroundColor:context.palette.background,body:SafeArea(child:AnimatedBuilder(animation:_controller,builder:(context,_){
      final t=Curves.easeOutCubic.transform(_controller.value);
      return Stack(fit:StackFit.expand,children:[
        CustomPaint(painter:_CreeperPainter(t)),
        Center(child:Opacity(opacity:t,child:Transform.scale(scale:.84+.16*t,child:Column(mainAxisSize:MainAxisSize.min,children:[
          Image.asset('assets/images/bs_logo.png',width:122,height:122,fit:BoxFit.contain),
          const SizedBox(height:18),
           Text('Bhakti Steps',style:TextStyle(fontSize:30,fontWeight:FontWeight.w800,color:context.palette.primary)),
          const SizedBox(height:6), Text('Every step matters',style:TextStyle(fontSize:14,color:context.palette.accentInk)),
          const SizedBox(height:18),
          Transform.scale(scale:t,child: Icon(Icons.local_florist_rounded,color:context.palette.accent,size:34)),
        ])))),
      ]);
    })));
  }
}
class _CreeperPainter extends CustomPainter{
 final double progress;
 const _CreeperPainter(this.progress);
 @override void paint(Canvas canvas,Size size){
  final stem=Paint()..color=const Color(0xFF74936D)..strokeWidth=2..style=PaintingStyle.stroke..strokeCap=StrokeCap.round;
  for(final side in [-1,1]){
    final x=side==-1?size.width*.14:size.width*.86;
    final dx=side.toDouble();
    final path=Path()..moveTo(x,size.height*.95)..cubicTo(x+dx*48,size.height*.72,x-dx*60,size.height*.50,x,size.height*.28)..cubicTo(x+dx*35,size.height*.18,x-dx*22,size.height*.10,x+dx*10,size.height*.04);
    final metric=path.computeMetrics().first;
    final extent=metric.length*progress;
    canvas.drawPath(metric.extractPath(0,extent),stem);
    final paint=Paint()..color=const Color(0xFF9FB68A);
    for(var i=1;i<=12;i++){
      final offset=metric.length*i/13;
      if(offset>extent)break;
      final tangent=metric.getTangentForOffset(offset);
      if(tangent==null)continue;
      final leafScale=math.min(1.0,(extent-offset)/24).toDouble();
      final direction=(i.isEven?1:-1)*dx;
      canvas.save();
      canvas.translate(tangent.position.dx,tangent.position.dy);
      canvas.rotate(tangent.angle+direction*.75);
      canvas.scale(leafScale,leafScale);
      final leaf=Path()..moveTo(0,0)..quadraticBezierTo(9,-11,24,0)..quadraticBezierTo(9,11,0,0)..close();
      canvas.drawPath(leaf,paint);
      canvas.restore();
    }
  }
 }
 @override bool shouldRepaint(covariant _CreeperPainter oldDelegate)=>oldDelegate.progress!=progress;
}
