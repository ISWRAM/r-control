import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';

/// Tema global de la app construido desde los colores guardados en
/// settings. Si no hay colores personalizados (0), conserva el esquema
/// indigo por defecto para no alterar instalaciones existentes.
ThemeData buildAppTheme(AppSettings settings) {
  final primary = settings.themePrimaryColor == 0
      ? Colors.indigo
      : Color(settings.themePrimaryColor);
  var scheme = ColorScheme.fromSeed(seedColor: primary);
  if (settings.themeSecondaryColor != 0) {
    scheme = scheme.copyWith(secondary: Color(settings.themeSecondaryColor));
  }
  return ThemeData(colorScheme: scheme, useMaterial3: true);
}

/// Convierte un ARGB int a `#RRGGBB` para mostrar al usuario.
String colorToHex(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Convierte `#RRGGBB` (o `#AARRGGBB`) a ARGB; null si es inválido.
int? colorFromHex(String raw) {
  var hex = raw.trim().replaceFirst('#', '');
  if (hex.length == 6) hex = 'FF$hex';
  if (hex.length != 8) return null;
  final value = int.tryParse(hex, radix: 16);
  return value;
}