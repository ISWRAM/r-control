import 'package:flutter_test/flutter_test.dart';
import 'package:inpos/models/app_settings.dart';
import 'package:inpos/models/product.dart';
import 'package:inpos/models/raw_material.dart';

void main() {
  group('AppSettings', () {
    test('defaults conservan vista grid y tema sin personalizar', () {
      const s = AppSettings();
      expect(s.posViewMode, 'grid');
      expect(s.themePrimaryColor, 0);
      expect(s.themeSecondaryColor, 0);
    });

    test('roundtrip local preserva vista y colores', () {
      const s = AppSettings(
          posViewMode: 'list', themePrimaryColor: 0xFF0F766E, themeSecondaryColor: 0xFFB45309);
      final back = AppSettings.fromLocalJson(s.toLocalJson());
      expect(back.posViewMode, 'list');
      expect(back.themePrimaryColor, 0xFF0F766E);
      expect(back.themeSecondaryColor, 0xFFB45309);
    });

    test('toMap omite colores en 0 y guarda vista', () {
      const s = AppSettings();
      expect(s.toMap().containsKey('themePrimaryColor'), isFalse);
      expect(s.toMap()['posViewMode'], 'grid');
    });
  });

  group('Product', () {
    test('madeToOrder no genera alerta de stock bajo', () {
      const normal = Product(currentStock: 0, minStock: 5);
      const made = Product(currentStock: 0, minStock: 5, madeToOrder: true);
      expect(normal.isLowStock, isTrue);
      expect(made.isLowStock, isFalse);
    });

    test('roundtrip local preserva receta y madeToOrder', () {
      const p = Product(
        name: 'Aguachile',
        recipe: [RecipeItem(materialId: 'm1', quantity: 150)],
        madeToOrder: true,
      );
      final back = Product.fromLocalJson(p.toLocalJson());
      expect(back.recipe.length, 1);
      expect(back.recipe.first.materialId, 'm1');
      expect(back.recipe.first.quantity, 150);
      expect(back.madeToOrder, isTrue);
    });
  });

  group('RawMaterial', () {
    test('roundtrip local preserva barcode y venta', () {
      const m = RawMaterial(
          name: 'Vasos',
          unit: 'pza',
          barcode: '7501234567890',
          availableForSale: true,
          salePrice: 1.0,
          unitCost: 1.0);
      final back = RawMaterial.fromLocalJson(m.toLocalJson());
      expect(back.barcode, '7501234567890');
      expect(back.availableForSale, isTrue);
      expect(back.salePrice, 1.0);
    });

    test('copyWith conserva barcode', () {
      const m = RawMaterial(barcode: 'abc');
      expect(m.copyWith(name: 'X').barcode, 'abc');
    });

    test('preparado conserva receta y caducidad', () {
      const salsa = RawMaterial(
        name: 'Salsa',
        unit: 'ml',
        recipe: [RecipeItem(materialId: 'jugo', quantity: 100)],
        shelfLifeDays: 14,
      );
      expect(salsa.isPrepared, isTrue);
      final back = RawMaterial.fromLocalJson(salsa.toLocalJson());
      expect(back.recipe.length, 1);
      expect(back.recipe.first.materialId, 'jugo');
      expect(back.shelfLifeDays, 14);
      expect(back.isPrepared, isTrue);
    });
  });
}