import 'package:material_ui/material_ui.dart';

const background = Color(0xff140123);
const panel = Color(0xff2a103d);
const muted = Color(0xffb5abc9);
const accent = Color(0xffef9bff);
const brand = LinearGradient(
  colors: [Color(0xff7746ff), Color(0xffc037e9), Color(0xfff431ff)],
);
final voiceTheme = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: background,
  colorScheme: ColorScheme.fromSeed(
    seedColor: accent,
    brightness: Brightness.dark,
    surface: panel,
    primary: accent,
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: background,
    centerTitle: false,
    scrolledUnderElevation: 0,
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: panel,
    hintStyle: const TextStyle(color: muted),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide.none,
    ),
  ),
  chipTheme: const ChipThemeData(
    side: BorderSide.none,
    selectedColor: Color(0xff744ac5),
  ),
);
