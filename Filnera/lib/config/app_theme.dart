import 'package:material_ui/material_ui.dart';

class AppTheme {
  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: Colors.orange),
    appBarTheme: const AppBarTheme(centerTitle: true),
  );
}
