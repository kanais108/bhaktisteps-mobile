import 'package:flutter/material.dart';
import '../../core/theme/app_palette.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class DailyVerse {
  final String reference,path,sanskrit,meaning;
  const DailyVerse(this.reference,this.path,this.sanskrit,this.meaning);
}

// Original Sanskrit text and independently written short meanings.
// The linked edition supplies Srila Prabhupada's translation and purport.
const devotionalVerses=[
  DailyVerse('Bhagavad-gita 2.47','2/47','karmaṇy evādhikāras te\nmā phaleṣu kadācana\nmā karma-phala-hetur bhūr\nmā te saṅgo ’stv akarmaṇi','Your responsibility is to act, not to claim the results. Do not let attachment to outcomes become your motive, or lead you to avoid your duty.'),
  DailyVerse('Bhagavad-gita 2.48','2/48','yoga-sthaḥ kuru karmāṇi\nsaṅgaṁ tyaktvā dhanañjaya\nsiddhy-asiddhyoḥ samo bhūtvā\nsamatvaṁ yoga ucyate','Perform your duty steadily, giving up attachment and remaining balanced in success and failure. Such equanimity is called yoga.'),
  DailyVerse('Bhagavad-gita 4.7','4/7','yadā yadā hi dharmasya\nglānir bhavati bhārata\nabhyutthānam adharmasya\ntadātmānaṁ sṛjāmy aham','Krishna manifests Himself whenever dharma declines and irreligion rises.'),
  DailyVerse('Bhagavad-gita 4.8','4/8','paritrāṇāya sādhūnāṁ\nvināśāya ca duṣkṛtām\ndharma-saṁsthāpanārthāya\nsambhavāmi yuge yuge','The Lord appears in every age to protect the saintly, overcome wrongdoing and restore dharma.'),
  DailyVerse('Bhagavad-gita 4.34','4/34','tad viddhi praṇipātena\nparipraśnena sevayā\nupadekṣyanti te jñānaṁ\njñāninas tattva-darśinaḥ','Seek spiritual knowledge through humble surrender, sincere questions and service to those who have realized the truth.'),
  DailyVerse('Bhagavad-gita 6.26','6/26','yato yato niścalati\nmanaś cañcalam asthiram\ntatas tato niyamyaitad\nātmany eva vaśaṁ nayet','Whenever the restless mind wanders, gently bring it back under control and return it to spiritual absorption.'),
  DailyVerse('Bhagavad-gita 7.7','7/7','mattaḥ parataraṁ nānyat\nkiñcid asti dhanañjaya\nmayi sarvam idaṁ protaṁ\nsūtre maṇi-gaṇā iva','Nothing is higher than Krishna; all things rest upon Him, as jewels are held together by a thread.'),
  DailyVerse('Bhagavad-gita 9.22','9/22','ananyāś cintayanto māṁ\nye janāḥ paryupāsate\nteṣāṁ nityābhiyuktānāṁ\nyoga-kṣemaṁ vahāmy aham','Krishna personally maintains what His exclusively devoted worshippers need and preserves what they have.'),
  DailyVerse('Bhagavad-gita 9.26','9/26','patraṁ puṣpaṁ phalaṁ toyaṁ\nyo me bhaktyā prayacchati\ntad ahaṁ bhakty-upahṛtam\naśnāmi prayatātmanaḥ','Krishna accepts even a simple leaf, flower, fruit or water when offered to Him with devotion and a pure heart.'),
  DailyVerse('Bhagavad-gita 9.27','9/27','yat karoṣi yad aśnāsi\nyaj juhoṣi dadāsi yat\nyat tapasyasi kaunteya\ntat kuruṣva mad-arpaṇam','Offer your activities, food, sacrifices, charity and austerities to Krishna.'),
  DailyVerse('Bhagavad-gita 9.34','9/34','man-manā bhava mad-bhakto\nmad-yājī māṁ namaskuru\nmām evaiṣyasi yuktvaivam\nātmānaṁ mat-parāyaṇaḥ','Think of Krishna, become His devotee, worship Him and offer Him respect. By dedicating yourself to Him, you will reach Him.'),
  DailyVerse('Bhagavad-gita 10.8','10/8','ahaṁ sarvasya prabhavo\nmattaḥ sarvaṁ pravartate\niti matvā bhajante māṁ\nbudhā bhāva-samanvitāḥ','Krishna is the origin of everything. Understanding this, the wise worship Him with heartfelt devotion.'),
  DailyVerse('Bhagavad-gita 10.9','10/9','mac-cittā mad-gata-prāṇā\nbodhayantaḥ parasparam\nkathayantaś ca māṁ nityaṁ\ntuṣyanti ca ramanti ca','Devotees find satisfaction and joy in remembering Krishna, sharing spiritual understanding and speaking about Him together.'),
  DailyVerse('Bhagavad-gita 12.8','12/8','mayy eva mana ādhatsva\nmayi buddhiṁ niveśaya\nnivasiṣyasi mayy eva\nata ūrdhvaṁ na saṁśayaḥ','Fix both mind and intelligence on Krishna; in this way you will live in Him without doubt.'),
  DailyVerse('Bhagavad-gita 18.65','18/65','man-manā bhava mad-bhakto\nmad-yājī māṁ namaskuru\nmām evaiṣyasi satyaṁ te\npratijāne priyo ’si me','Krishna asks us to remember, worship and honour Him with devotion, promising that we will reach Him because we are dear to Him.'),
  DailyVerse('Bhagavad-gita 18.66','18/66','sarva-dharmān parityajya\nmām ekaṁ śaraṇaṁ vraja\nahaṁ tvāṁ sarva-pāpebhyo\nmokṣayiṣyāmi mā śucaḥ','Take exclusive shelter of Krishna. He promises deliverance from sinful reactions and tells us not to grieve.'),
];
DailyVerse verseForDate(DateTime date){
  final days=DateTime.utc(date.year,date.month,date.day).difference(DateTime.utc(2026,1,1)).inDays;
  return devotionalVerses[days%devotionalVerses.length];
}
class DailyVerseCard extends StatelessWidget{
  const DailyVerseCard({super.key});
  @override
  Widget build(BuildContext context){
    final v=verseForDate(DateTime.now());
    final uri=Uri.https('vedabase.io','/en/library/bg/${v.path}/');
    return Card(color:context.palette.background,child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Row(children:[Icon(Icons.menu_book_rounded,color:context.palette.accentInk),SizedBox(width:8),Expanded(child:Text('Verse of the Day',style:TextStyle(fontWeight:FontWeight.w800,fontSize:18,color:context.palette.accentInk)))]),
      const SizedBox(height:7),
      Text(v.reference,style: TextStyle(fontWeight:FontWeight.w700,color:context.palette.primary)),
      const SizedBox(height:9),
      SelectableText(v.sanskrit,style:const TextStyle(fontSize:15,fontWeight:FontWeight.w600,color:Color(0xFF1E293B),height:1.5)),
      const SizedBox(height:10),
      const Text('Short meaning',style:TextStyle(fontWeight:FontWeight.w700,color:Color(0xFF475569))),
      const SizedBox(height:3),
      Text(v.meaning,style:const TextStyle(fontSize:14,color:Color(0xFF334155),height:1.45)),
      const SizedBox(height:7),
      Wrap(spacing:8,runSpacing:4,children:[
        TextButton.icon(onPressed:()async{
          final ok=await launchUrl(uri,mode:LaunchMode.externalApplication);
          if(!ok&&context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Unable to open Vedabase.')));
        },icon:const Icon(Icons.open_in_new),label:const Text('Translation & purport')),
        IconButton(tooltip:'Copy verse and reference',onPressed:()async{
          await Clipboard.setData(ClipboardData(text:'${v.reference}\n\n${v.sanskrit}\n\nShort meaning: ${v.meaning}\n$uri'));
          if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Verse copied.')));
        },icon:const Icon(Icons.copy_outlined)),
      ]),
      const Text('Short meaning is a Bhakti Steps summary. Read Srila Prabhupada’s full translation and purport on Vedabase.',style:TextStyle(fontSize:11,color:Color(0xFF475569))),
    ])));
  }
}
