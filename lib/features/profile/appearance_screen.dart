import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/devotional_motion.dart';
import '../../core/theme/appearance_provider.dart';

class AppearanceScreen extends ConsumerStatefulWidget {
  const AppearanceScreen({super.key});
  @override
  ConsumerState<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends ConsumerState<AppearanceScreen> {
  bool saving = false;

  Future<void> choose(AppAppearance next) async {
    if (saving || ref.read(appearanceProvider) == next) return;
    setState(() => saving = true);
    final saved = await ref.read(appearanceProvider.notifier).select(next);
    if (!mounted) return;
    setState(() => saving = false);
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to save your theme. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(appearanceProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Appearance')),
      body: SafeArea(child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text('Make Bhakti Steps yours', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          const Text('Choose a colour theme. Changes apply immediately and are saved on this device.'),
          const SizedBox(height: 14),
          DevotionalReveal(child:_ThemePreview(palette: selected.palette, name: selected.label)),
          const SizedBox(height: 18),
          Text('Colour themes', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          for(final theme in AppAppearance.values) Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _ThemeOption(
              theme: theme,
              selected: theme == selected,
              enabled: !saving,
              onTap: () => choose(theme),
            ),
          ),
          if(saving) const LinearProgressIndicator(),
          const SizedBox(height: 8),
          const Text('All four themes use light backgrounds. Your sadhana, reading progress, events and account settings are unchanged.'),
        ],
      )),
    );
  }
}

class _ThemePreview extends StatelessWidget {
  final AppPalette palette;
  final String name;
  const _ThemePreview({required this.palette, required this.name});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: palette.background,
      borderRadius: BorderRadius.circular(20), border: Border.all(color: palette.primarySoft)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,children: [
      Container(padding: const EdgeInsets.all(16),decoration:BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(colors:[palette.primaryDark,palette.primary]),
      ),child: Row(children:[
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(name.toUpperCase(),style: const TextStyle(color:Colors.white70,fontSize:11,fontWeight:FontWeight.w600)),
          const SizedBox(height:6),
          const Text('Hare Krishna!',style: TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w800)),
        ])),
        Icon(Icons.local_florist_outlined,color:palette.accent.withValues(alpha:1),size:34),
      ])),
      const SizedBox(height:10),
      Row(children:[
        Expanded(child:_sample(Icons.headphones_rounded,'Vani',palette.primarySoft,palette.primary)),
        const SizedBox(width:8),
        Expanded(child:_sample(Icons.calendar_month_outlined,'Calendar',palette.secondaryTile,palette.primaryDark)),
        const SizedBox(width:8),
        Expanded(child:_sample(Icons.menu_book_outlined,'Library',palette.readingTile,palette.primaryDark)),
      ]),
    ]),
  );

  Widget _sample(IconData icon,String label,Color background,Color foreground) => Container(
    padding:const EdgeInsets.symmetric(horizontal:3,vertical:10),
    decoration:BoxDecoration(color:background,borderRadius:BorderRadius.circular(12)),
    child:Column(children:[Icon(icon,color:foreground,size:23),const SizedBox(height:4),
      Text(label,textAlign:TextAlign.center,style:TextStyle(fontSize:11,fontWeight:FontWeight.w600,color:foreground))]),
  );
}

class _ThemeOption extends StatelessWidget {
  final AppAppearance theme;
  final bool selected, enabled;
  final VoidCallback onTap;
  const _ThemeOption({required this.theme,required this.selected,required this.enabled,required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p=theme.palette;
    return Semantics(
      button:true,selected:selected,enabled:enabled,
      label:theme.label,excludeSemantics:true,
      onTap:enabled?onTap:null,
      child:Material(
        color:Colors.white,
        shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),
          side:BorderSide(color:selected?context.palette.primary:const Color(0xFFE5E2DC),width:selected?2:1)),
        clipBehavior:Clip.antiAlias,
        child:InkWell(onTap:enabled?onTap:null,child:Padding(
          padding:const EdgeInsets.all(14),
          child:Row(children:[
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(theme.label+(theme==AppAppearance.royal?' · Default':''),style:const TextStyle(fontSize:15,fontWeight:FontWeight.w800)),
              const SizedBox(height:4),
              Text(theme.description,style:Theme.of(context).textTheme.bodySmall),
              const SizedBox(height:10),
              Wrap(spacing:6,runSpacing:6,children:[
                for(final c in [p.primary,p.primaryDark,p.primarySoft,p.accent,p.background])
                  Container(width:26,height:26,decoration:BoxDecoration(color:c,borderRadius:BorderRadius.circular(7),
                    border:Border.all(color:const Color(0xFFE5E2DC)))),
              ]),
            ])),
            const SizedBox(width:8),
            AnimatedSwitcher(duration:devotionalMotionDuration(context),child:Icon(selected?Icons.check_circle_rounded:Icons.radio_button_unchecked,
              key:ValueKey(selected), color:selected?context.palette.primary:const Color(0xFF64748B),size:26)),
          ]),
        )),
      ),
    );
  }
}
