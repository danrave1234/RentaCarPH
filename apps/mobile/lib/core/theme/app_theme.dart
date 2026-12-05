import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

const crimson = Color(0xff990000);
const red = Color(0xffb91c1c);
const brightRed = Color(0xffdc2626);
const rose = Color(0xfffef2f2);
const roseTint = Color(0xfffee2e2);
const canvas = Color(0xfff8f9fa);
const ink = Color(0xff20242b);
const muted = Color(0xff596370);
const line = Color(0xffdfe3e8);

ThemeData renterTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: red,
      primary: red,
      surface: Colors.white,
    ),
  );
  return base.copyWith(
    scaffoldBackgroundColor: canvas,
    textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme)
        .apply(bodyColor: ink, displayColor: ink),
    appBarTheme: const AppBarTheme(
      backgroundColor: crimson,
      foregroundColor: Colors.white,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: line),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: crimson,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 46),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      selectedColor: roseTint,
      backgroundColor: Colors.white,
      side: const BorderSide(color: line),
    ),
    dividerTheme: const DividerThemeData(color: line, thickness: 1),
  );
}
