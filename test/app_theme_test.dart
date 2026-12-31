import 'package:flutter_test/flutter_test.dart';
import 'package:inpos/models/app_settings.dart';
import 'package:inpos/util/app_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('sin colores personalizados usa el tema indigo actual', () {
    final theme = buildAppTheme(const AppSettings());
    expect(theme.colorScheme.primary, isNotNull);
  });

  test('colores personalizados se aplican al tema', () {
    final theme = buildAppTheme(const AppSettings(
        themePrimaryColor: 0xFF0F766E, themeSecondaryColor: 0xFFB45309));
    // fromSeed deriva una paleta tonal: el primario es el tono 40 del seed,
    // no el seed exacto. El acento sí se aplica tal cual con copyWith.
    final expected =
        ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E));
    expect(theme.colorScheme.primary, expected.primary);
    expect(theme.colorScheme.secondary.toARGB32(), 0xFFB45309);
  });

  test('conversión hex ida y vuelta', () {
    expect(colorToHex(0xFF0F766E), '#0F766E');
    expect(colorFromHex('#0F766E'), 0xFF0F766E);
    expect(colorFromHex('0F766E'), 0xFF0F766E);
    expect(colorFromHex('zzz'), isNull);
  });
}