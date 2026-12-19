import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class AppTheme {
  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.secondary,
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
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primary,
      linearTrackColor: AppColors.primarySoft,
      circularTrackColor: AppColors.primarySoft,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: AppColors.primarySoft,
      side: const BorderSide(color:AppColors.border),
      checkmarkColor:AppColors.primary,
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
        foregroundColor:AppColors.primary,minimumSize:const Size(48,48),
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
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.background,
      shape: RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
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
