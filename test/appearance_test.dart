import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobile_app/core/theme/app_palette.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/core/theme/appearance_provider.dart';
import 'package:mobile_app/features/profile/appearance_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SharedPreferences> preferences(Map<String,Object> initial) async {
    SharedPreferences.setMockInitialValues(initial);
    return SharedPreferences.getInstance();
  }

  ProviderContainer container(SharedPreferences prefs) => ProviderContainer(
    overrides:[appearancePreferencesProvider.overrideWithValue(prefs)],
  );

  test('Royal is the default and invalid saved names fall back safely', () async {
    for (final initial in <Map<String,Object>>[
      {}, {appearancePreferenceKey:'unknown'}, {appearancePreferenceKey:42},
    ]) {
      final c=container(await preferences(initial));
      expect(c.read(appearanceProvider),AppAppearance.royal);
      c.dispose();
    }
  });

  test('all four choices save locally and restore on a new container', () async {
    final prefs=await preferences({});
    final c=container(prefs);
    for(final choice in AppAppearance.values) {
      expect(await c.read(appearanceProvider.notifier).select(choice),isTrue);
      expect(c.read(appearanceProvider),choice);
      expect(prefs.getString(appearancePreferenceKey),choice.name);
      final restored=container(prefs);
      expect(restored.read(appearanceProvider),choice);
      restored.dispose();
    }
    c.dispose();
  });

  double contrast(Color a,Color b){
    final x=a.computeLuminance(),y=b.computeLuminance();
    return x>y?(x+.05)/(y+.05):(y+.05)/(x+.05);
  }

  test('brand colours have appropriate contrast on actual backgrounds',(){
    for(final choice in AppAppearance.values){
      final p=choice.palette;
      expect(contrast(Colors.white,p.primary),greaterThanOrEqualTo(4.5),reason:choice.label);
      expect(contrast(p.accentInk,p.background),greaterThanOrEqualTo(4.5),reason:choice.label);
      expect(contrast(p.primary,p.primarySoft),greaterThanOrEqualTo(4.5),reason:choice.label);
      final theme=AppTheme.forAppearance(choice);
      expect(theme.colorScheme.primary,p.primary);
      expect(theme.scaffoldBackgroundColor,p.background);
      expect(theme.extension<AppPalette>()?.primary,p.primary);
    }
  });

  testWidgets('appearance options update the inherited theme and persist without a new route', (tester) async {
    final prefs=await preferences({});
    final c=container(prefs);
    await tester.pumpWidget(UncontrolledProviderScope(
      container:c,
      child:Consumer(builder:(context,ref,child) {
        final choice=ref.watch(appearanceProvider);
        return MaterialApp(
          theme:AppTheme.forAppearance(choice),themeAnimationDuration:Duration.zero,
          home:const AppearanceScreen(),
        );
      }),
    ));
    await tester.pumpAndSettle();
    for(final choice in [AppAppearance.peacock,AppAppearance.vrindavan,AppAppearance.midnight,AppAppearance.royal]){
      final label=choice==AppAppearance.royal?'Royal · Default':choice.label;
      final item=find.text(label);
      await tester.ensureVisible(item);
      await tester.tap(item);
      await tester.pumpAndSettle();
      expect(c.read(appearanceProvider),choice);
      final ctx=tester.element(find.byType(AppearanceScreen));
      expect(ctx.palette.primary,choice.palette.primary);
      expect(prefs.getString(appearancePreferenceKey),choice.name);
      expect(tester.takeException(),isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    c.dispose();
  });
}
