import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'colors.dart';
import 'typography.dart';

abstract final class QRadius {
  static const card = 22.0;
  static const tile = 16.0;
  static const button = 16.0;
  static const pill = 999.0;
}

ThemeData buildQTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: QColors.ink,
    onPrimary: QColors.onInk,
    secondary: QColors.teal,
    onSecondary: QColors.onInk,
    error: QColors.danger,
    onError: QColors.onInk,
    surface: QColors.surface,
    onSurface: QColors.ink,
    surfaceContainerHighest: QColors.track,
    outline: QColors.line,
    outlineVariant: QColors.line,
  );

  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: QColors.line),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: QColors.canvas,
    fontFamily: QFonts.text,
    fontFamilyFallback: QFonts.fallback,
    splashFactory: InkSparkle.splashFactory,
    textTheme: const TextTheme(
      displayLarge: QText.displayLarge,
      headlineMedium: QText.display,
      titleLarge: QText.title,
      titleMedium: QText.heading,
      bodyLarge: QText.body,
      bodyMedium: QText.body,
      bodySmall: QText.secondary,
      labelLarge: QText.button,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: QColors.canvas,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: QColors.ink,
      titleTextStyle: QText.title,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: QColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: QText.body.copyWith(color: QColors.muted),
      labelStyle: QText.secondary,
      floatingLabelStyle: QText.secondary.copyWith(color: QColors.ink),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(borderSide: const BorderSide(color: QColors.ink, width: 1.4)),
      errorBorder: inputBorder.copyWith(borderSide: const BorderSide(color: QColors.danger)),
      focusedErrorBorder: inputBorder.copyWith(borderSide: const BorderSide(color: QColors.danger, width: 1.4)),
      errorStyle: QText.caption.copyWith(color: QColors.danger),
    ),
    dividerTheme: const DividerThemeData(color: QColors.line, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: QColors.ink,
      contentTextStyle: QText.bodyStrong.copyWith(color: QColors.onInk),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: QColors.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: QColors.lineStrong,
      dragHandleSize: Size(40, 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: QColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(QRadius.card)),
      titleTextStyle: QText.title,
      contentTextStyle: QText.body.copyWith(color: QColors.inkSoft),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => QColors.surface),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? QColors.teal : QColors.lineStrong,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: QColors.ink),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: QColors.ink,
      selectionColor: QColors.tealSoft,
      selectionHandleColor: QColors.teal,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
  );
}
