import 'package:flutter/material.dart';

// same palette as frontend/src/App.css
const teal = Color(0xFF0E7C7B);
const tealDark = Color(0xFF0A6463);
const tealSoft = Color(0xFFE4F2F0);
const ink = Color(0xFF14302F);
const muted = Color(0xFF566B69);
const line = Color(0xFFCDD9D7);
const lineSoft = Color(0xFFE1E8E6);
const bg = Color(0xFFF3F6F5);
const coral = Color(0xFFBF4526);
const coralSoft = Color(0xFFFDEAE3);
const purple = Color(0xFF5B2BC4);
const purpleSoft = Color(0xFFECE7FD);
const errorRed = Color(0xFFB42318);
const amber = Color(0xFFB7791F);
const amberSoft = Color(0xFFFCF1DA);
const green = Color(0xFF1B7F4B);
const greenSoft = Color(0xFFE1F4E9);

Color hexColor(String hex) {
  final cleaned = hex.replaceFirst('#', '');
  return Color(
    int.parse(cleaned.length == 6 ? 'FF$cleaned' : cleaned, radix: 16),
  );
}

/// a pale tint of a tag color, like the web's color-mix(... 18%, white)
Color tagBackground(Color c) =>
    Color.alphaBlend(c.withValues(alpha: 0.18), Colors.white);

/// a darker version of a tag color for the text
Color tagForeground(Color c) =>
    Color.alphaBlend(Colors.black.withValues(alpha: 0.4), c);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: teal,
    primary: teal,
    surface: Colors.white,
  ).copyWith(error: errorRed);
  final radius = BorderRadius.circular(10);
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: color, width: width),
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    textTheme: Typography.material2021().black.apply(
      bodyColor: ink,
      displayColor: ink,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: ink,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border(line),
      enabledBorder: border(line),
      focusedBorder: border(teal, 2),
      errorBorder: border(errorRed),
      labelStyle: const TextStyle(color: muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: teal,
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(64, 48),
        side: const BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: teal),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: lineSoft),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dividerTheme: const DividerThemeData(color: lineSoft, space: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: coral,
      foregroundColor: Colors.white,
    ),
  );
}

/// A group's background picture on the web is an illustration; here each scene is a gradient.
class SceneStyle {
  const SceneStyle(this.colors, this.accent);
  final List<Color> colors;
  final Color accent;
}

const sceneOptions = [
  ('beach', 'Beach'),
  ('city', 'City'),
  ('ridge', 'Mountains'),
  ('desert', 'Desert'),
  ('night', 'Night lake'),
  ('snow', 'Snow'),
];

const _autoScenes = ['beach', 'city', 'ridge'];

const sceneStyles = <String, SceneStyle>{
  'beach': SceneStyle([
    Color(0xFF0E7C7B),
    Color(0xFF47B5B0),
  ], Color(0xFFE4703A)),
  'city': SceneStyle([Color(0xFF3B1B12), Color(0xFFC4583A)], Color(0xFFE0A93B)),
  'ridge': SceneStyle([
    Color(0xFF11301C),
    Color(0xFF4F8A5B),
  ], Color(0xFFE4703A)),
  'desert': SceneStyle([
    Color(0xFF8A4A1F),
    Color(0xFFE0A24F),
  ], Color(0xFF24505C)),
  'night': SceneStyle([
    Color(0xFF0C1E3A),
    Color(0xFF2E5A8F),
  ], Color(0xFFE0A93B)),
  'snow': SceneStyle([Color(0xFF3D6A82), Color(0xFFBBD7E5)], Color(0xFFC94F7C)),
};

/// groups that never picked a background get one of the first 3, based on the id
String sceneFor(String id, String? scene) {
  if (scene != null && sceneStyles.containsKey(scene)) return scene;
  var n = 0;
  for (final unit in id.codeUnits) {
    n = (n * 37 + unit) % 9973;
  }
  return _autoScenes[n % _autoScenes.length];
}
