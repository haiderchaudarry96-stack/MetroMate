import 'package:material_ui/material_ui.dart';

const ink = Color(0xff121212);
const muted = Color(0xff585858);
const brand = Color(0xff285b16);
const olive = Color(0xff5f6b48);
const lime = Color(0xffd5f59a);
const actionGreen = Color(0xff98e23a);
const outline = Color(0xffcbd5e1);
const pale = Color(0xfff5f7f2);
const warning = Color(0xfffff0d1);

ThemeData metroTheme() {
  final colors = ColorScheme.fromSeed(seedColor: brand).copyWith(
    surface: const Color(0xfffdfdfd),
    primary: brand,
    onSurface: ink,
    outline: outline,
    error: const Color(0xffb91818),
  );
  final base = ThemeData(
    fontFamily: 'Montserrat',
    colorScheme: colors,
    useMaterial3: true,
  );
  const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(8)),
  );
  return base.copyWith(
    scaffoldBackgroundColor: colors.surface,
    textTheme: base.textTheme.copyWith(
      headlineSmall: const TextStyle(
        fontFamily: 'Raleway',
        fontSize: 26,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      titleLarge: const TextStyle(
        fontFamily: 'Raleway',
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      titleMedium: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: const TextStyle(
        fontFamily: 'Montserrat',
        color: ink,
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
      shape: const Border(bottom: BorderSide(color: outline)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: actionGreen,
        foregroundColor: const Color(0xff1e3b0d),
        minimumSize: const Size(48, 48),
        shape: shape,
        textStyle: const TextStyle(
          fontFamily: 'Montserrat',
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: brand,
        side: const BorderSide(color: outline),
        minimumSize: const Size(48, 48),
        shape: shape,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: outline),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
  );
}
