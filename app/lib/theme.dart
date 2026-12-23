import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Couleurs de la maquette : beige et noir de l'ÉPT, orange brique pour le direct.
class C {
  static const bg = Color(0xFFEDE3CF); // fond beige
  static const card = Color(0xFFF7F1E4); // cartes claires
  static const line = Color(0xFFE2D6BE); // séparateurs
  static const ink = Color(0xFF121212); // noir
  static const ink2 = Color(0xFF3A3328); // texte secondaire sur beige
  static const muted = Color(0xFF5A5040); // petits libellés sur beige
  static const onInk = Color(0xFFEDE3CF); // texte sur noir
  static const onInkMuted = Color(0xFFCFC3AC); // texte secondaire sur noir
  static const inkBorder = Color(0xFF3A352C); // bordures sur noir
  static const live = Color(0xFFC2410C); // orange brique : en direct, capitaine, à saisir
  static const gold = Color(0xFFE9C53A); // jaune des maillots
}

/// Titres et chiffres en Anton (affiche de match), texte courant en Inter.
TextStyle big(double size, {Color color = C.ink, double height = 1.05}) =>
    GoogleFonts.anton(fontSize: size, color: color, height: height);

TextStyle body(double size, {Color color = C.ink, FontWeight weight = FontWeight.w400}) =>
    GoogleFonts.inter(fontSize: size, color: color, fontWeight: weight);

ThemeData buildTheme() {
  final base = ThemeData.light(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    colorScheme: base.colorScheme.copyWith(
      primary: C.ink,
      onPrimary: C.onInk,
      secondary: C.live,
      surface: C.card,
      onSurface: C.ink,
      error: C.live,
    ),
    textTheme: base.textTheme.apply(fontFamily: GoogleFonts.inter().fontFamily, bodyColor: C.ink, displayColor: C.ink),
    appBarTheme: AppBarTheme(
      backgroundColor: C.bg,
      foregroundColor: C.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: big(24),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.ink,
        foregroundColor: C.onInk,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: big(18),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: C.ink,
        minimumSize: const Size.fromHeight(48),
        side: const BorderSide(color: C.ink, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: body(14, weight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: C.ink, textStyle: body(14, weight: FontWeight.w700)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.card,
      labelStyle: body(14, color: C.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.ink, width: 2)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.ink, width: 2)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.live, width: 2)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: C.ink,
      contentTextStyle: body(14, color: C.onInk),
      behavior: SnackBarBehavior.floating,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.onInk : C.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.ink : C.line),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: C.bg, showDragHandle: true),
  );
}
