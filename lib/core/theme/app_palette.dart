import 'package:flutter/material.dart';

enum AppAppearance { royal, peacock, vrindavan, midnight }

extension AppearanceDetails on AppAppearance {
  String get label => switch (this) {
    AppAppearance.royal => 'Royal',
    AppAppearance.peacock => 'Peacock',
    AppAppearance.vrindavan => 'Vrindavan',
    AppAppearance.midnight => 'Midnight',
  };

  String get description => switch (this) {
    AppAppearance.royal => 'Royal violet, lavender and antique gold',
    AppAppearance.peacock => 'Peacock teal, aqua and muted gold',
    AppAppearance.vrindavan => 'Forest green, sage and earthy gold',
    AppAppearance.midnight => 'Deep indigo, mist blue and soft gold',
  };

  AppPalette get palette => switch (this) {
    AppAppearance.royal => AppPalette.royal,
    AppAppearance.peacock => AppPalette.peacock,
    AppAppearance.vrindavan => AppPalette.vrindavan,
    AppAppearance.midnight => AppPalette.midnight,
  };
}

/// All variants are light themes. Status/error colours remain semantic.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color primary;
  final Color primaryDark;
  final Color primarySoft;
  final Color accent;
  final Color accentInk;
  final Color secondarySoft;
  final Color background;
  final Color secondaryTile;
  final Color readingTile;
  final Color practiceTile;

  const AppPalette({
    required this.primary,
    required this.primaryDark,
    required this.primarySoft,
    required this.accent,
    required this.accentInk,
    required this.secondarySoft,
    required this.background,
    required this.secondaryTile,
    required this.readingTile,
    required this.practiceTile,
  });

  static const royal = AppPalette(
    primary: Color(0xFF433878), primaryDark: Color(0xFF282044),
    primarySoft: Color(0xFFE7DFF7), accent: Color(0xFF9A6C37),
    accentInk: Color(0xFF795022), secondarySoft: Color(0xFFF5EBDD),
    background: Color(0xFFF7F5FC), secondaryTile: Color(0xFFDFE7FC),
    practiceTile: Color(0xFFDDF1EA), readingTile: Color(0xFFF1E2F3),
  );
  static const peacock = AppPalette(
    primary: Color(0xFF075E68), primaryDark: Color(0xFF123E49),
    primarySoft: Color(0xFFD5EEEA), accent: Color(0xFFB58A3B),
    accentInk: Color(0xFF765318), secondarySoft: Color(0xFFF5EDD9),
    background: Color(0xFFF0F8F7), secondaryTile: Color(0xFFDDEBF7),
    practiceTile: Color(0xFFE2EFE0), readingTile: Color(0xFFE9E6F5),
  );
  static const vrindavan = AppPalette(
    primary: Color(0xFF345D49), primaryDark: Color(0xFF223F34),
    primarySoft: Color(0xFFDFEBDD), accent: Color(0xFFA16E36),
    accentInk: Color(0xFF795126), secondarySoft: Color(0xFFF4EADB),
    background: Color(0xFFF5F8F2), secondaryTile: Color(0xFFDBE9E8),
    practiceTile: Color(0xFFEDF0D9), readingTile: Color(0xFFE9E5D9),
  );
  static const midnight = AppPalette(
    primary: Color(0xFF20365B), primaryDark: Color(0xFF101D35),
    primarySoft: Color(0xFFDFE7F7), accent: Color(0xFFB18B49),
    accentInk: Color(0xFF795A23), secondarySoft: Color(0xFFF4ECD9),
    background: Color(0xFFF0F3F9), secondaryTile: Color(0xFFD5EFEE),
    practiceTile: Color(0xFFE7E4F5), readingTile: Color(0xFFE3E9F0),
  );

  @override
  AppPalette copyWith({
    Color? primary, Color? primaryDark, Color? primarySoft, Color? accent,
    Color? accentInk, Color? secondarySoft, Color? background,
    Color? secondaryTile, Color? readingTile, Color? practiceTile,
  }) => AppPalette(
    primary:primary??this.primary, primaryDark:primaryDark??this.primaryDark,
    primarySoft:primarySoft??this.primarySoft, accent:accent??this.accent,
    accentInk:accentInk??this.accentInk, secondarySoft:secondarySoft??this.secondarySoft,
    background:background??this.background, secondaryTile:secondaryTile??this.secondaryTile,
    readingTile:readingTile??this.readingTile, practiceTile:practiceTile??this.practiceTile,
  );

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if(other==null)return this;
    return AppPalette(
      primary:Color.lerp(primary,other.primary,t)!,
      primaryDark:Color.lerp(primaryDark,other.primaryDark,t)!,
      primarySoft:Color.lerp(primarySoft,other.primarySoft,t)!,
      accent:Color.lerp(accent,other.accent,t)!,
      accentInk:Color.lerp(accentInk,other.accentInk,t)!,
      secondarySoft:Color.lerp(secondarySoft,other.secondarySoft,t)!,
      background:Color.lerp(background,other.background,t)!,
      secondaryTile:Color.lerp(secondaryTile,other.secondaryTile,t)!,
      readingTile:Color.lerp(readingTile,other.readingTile,t)!,
      practiceTile:Color.lerp(practiceTile,other.practiceTile,t)!,
    );
  }
}

/// Registers an inherited theme dependency so existing routes repaint in place.
extension DevotionalPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>() ?? AppPalette.royal;
}
