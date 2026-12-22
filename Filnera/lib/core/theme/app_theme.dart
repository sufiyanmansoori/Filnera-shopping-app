import 'package:material_ui/material_ui.dart';

class AppTheme {
  static ThemeData light() =>
      ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF2F6BFF));
  static ThemeData dark() => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorSchemeSeed: const Color(0xFF2F6BFF),
  );
}
