import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/home/home_sadhana_card.dart';
import 'package:mobile_app/core/theme/app_theme.dart';

void main(){
  Future<void> show(WidgetTester tester,Map<String,dynamic>? entry,int? library,{double scale=1,VoidCallback? onOpen})async{
    await tester.pumpWidget(MaterialApp(
      theme:AppTheme.lightTheme,
      home:MediaQuery(data:MediaQueryData(textScaler:TextScaler.linear(scale)),child:Scaffold(body:SingleChildScrollView(
        child:Center(child:SizedBox(width:340,child:SavedSadhanaSummary(entry:entry,libraryMinutes:library,onOpen:onOpen??(){}))),
      ))),
    ));
  }
  testWidgets('saved rounds, reading and hearing are shown without invented goals',(tester)async{
    await show(tester,{'japaRounds':12,'japaTarget':16,'readingMinutes':20,'totalReadingMinutes':30,'hearingPrabhupadaMinutes':5,'hearingGuruMinutes':7},10);
    expect(find.text('12/16'),findsOneWidget);
    expect(find.text('30'),findsOneWidget);
    expect(find.text('12'),findsOneWidget);
    expect(tester.widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator)).value,.75);
  });
  testWidgets('no submission displays missing values and no assumed target',(tester)async{
    await show(tester,null,null);
    expect(find.text('Daily entry not submitted'),findsOneWidget);
    expect(find.text('—'),findsNWidgets(3));
    expect(find.byType(CircularProgressIndicator),findsNothing);
  });
  testWidgets('uses server combined minutes when the live library total is unavailable',(tester)async{
    await show(tester,{'japaRounds':4,'readingMinutes':10,'totalReadingMinutes':23},null);
    expect(find.text('23'),findsOneWidget);
    expect(find.byType(CircularProgressIndicator),findsNothing);
  });
  testWidgets('large text uses stacked metrics and remains tappable',(tester)async{
    var tapped=false;
    await show(tester,{'japaRounds':16,'japaTarget':16,'readingMinutes':20},0,scale:1.7,onOpen:()=>tapped=true);
    await tester.tap(find.text('Today’s sadhana'));
    await tester.pump();
    expect(tapped,isTrue);
    expect(tester.takeException(),isNull);
  });
}
