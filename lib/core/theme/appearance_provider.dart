import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_palette.dart';

const appearancePreferenceKey = 'bhaktisteps.appearance.v1';

final appearancePreferencesProvider = Provider<SharedPreferences?>((ref) => null);
final appearanceProvider = NotifierProvider<AppearanceController, AppAppearance>(
  AppearanceController.new,
);

class AppearanceController extends Notifier<AppAppearance> {
  @override
  AppAppearance build() {
    final saved = ref.watch(appearancePreferencesProvider)?.getString(appearancePreferenceKey);
    return AppAppearance.values.firstWhere(
      (theme) => theme.name == saved, orElse: () => AppAppearance.royal,
    );
  }

  /// Only update the live selection once the device has saved it.
  Future<bool> select(AppAppearance next) async {
    try {
      final prefs = ref.read(appearancePreferencesProvider) ?? await SharedPreferences.getInstance();
      if (!await prefs.setString(appearancePreferenceKey, next.name)) return false;
      state = next;
      return true;
    } catch (_) {
      return false;
    }
  }
}
