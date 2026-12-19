import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'app_palette.dart';

class AppTheme {
  static ThemeData get lightTheme => forAppearance(AppAppearance.royal);

  static ThemeData forAppearance(AppAppearance appearance) {
    final palette=appearance.palette;
    return ThemeData(
    extensions: [palette],
    useMaterial3: true,
    scaffoldBackgroundColor: palette.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: palette.primary,
      primary: palette.primary,
      onPrimary: Colors.white,
      primaryContainer: palette.primarySoft,
      onPrimaryContainer: palette.primaryDark,
      secondaryContainer: palette.secondarySoft,
      onSecondaryContainer: palette.accentInk,
      secondary: palette.accentInk,
      onSecondary: Colors.white,
      surface: Colors.white,
      onSurface: AppColors.textPrimary,
      error: AppColors.error,
    ),
    appBarTheme: const AppBarTheme(elevation: 0, centerTitle: true),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color:AppColors.border)),
    ),
    dividerTheme: const DividerThemeData(color:AppColors.border,thickness:1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: palette.primary,
      linearTrackColor: palette.primarySoft,
      circularTrackColor: palette.primarySoft,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: palette.primarySoft,
      side: const BorderSide(color:AppColors.border),
      checkmarkColor:palette.primary,
      labelStyle:const TextStyle(color:AppColors.textPrimary,fontWeight:FontWeight.w600),
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(24)),
      padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:FilledButton.styleFrom(
        minimumSize:const Size(48,48),
        shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14)),
        textStyle:const TextStyle(fontSize:14,fontWeight:FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style:OutlinedButton.styleFrom(
        foregroundColor:palette.primary,minimumSize:const Size(48,48),
        side:const BorderSide(color:AppColors.border),
        shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14)),
        textStyle:const TextStyle(fontSize:14,fontWeight:FontWeight.w600),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical:14,horizontal:20),
        shape: RoundedRectangleBorder(borderRadius:BorderRadius.circular(14)),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.background,
      shape: const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled:true,fillColor:Colors.white,
      contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:14),
      border:OutlineInputBorder(borderRadius:BorderRadius.circular(14)),
    ),
    textTheme: const TextTheme(
      titleLarge:TextStyle(fontWeight:FontWeight.bold),
      bodyMedium:TextStyle(fontSize:14),
    ),
    );
  }
}
