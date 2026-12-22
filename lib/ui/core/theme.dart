import 'package:flutter/material.dart';

/// The app's teal Material 3 theme for [brightness].
ThemeData buildTheme(Brightness brightness) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: Colors.teal,
    brightness: brightness,
  ),
  // Hints and errors wrap instead of ending in "…", on every field.
  inputDecorationTheme: const InputDecorationThemeData(
    helperMaxLines: 3,
    errorMaxLines: 3,
  ),
);
