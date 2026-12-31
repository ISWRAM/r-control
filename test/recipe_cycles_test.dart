import 'package:flutter_test/flutter_test.dart';
import 'package:inpos/models/raw_material.dart';
import 'package:inpos/util/recipe_utils.dart';

void main() {
  const a = RawMaterial(
      id: 'a', name: 'A', recipe: [RecipeItem(materialId: 'b', quantity: 1)]);
  const b = RawMaterial(
      id: 'b', name: 'B', recipe: [RecipeItem(materialId: 'a', quantity: 1)]);
  const c = RawMaterial(id: 'c', name: 'C');
  const self = RawMaterial(
      id: 's', name: 'S', recipe: [RecipeItem(materialId: 's', quantity: 1)]);
  const d = RawMaterial(
      id: 'd', name: 'D', recipe: [RecipeItem(materialId: 'c', quantity: 2)]);

  test('auto-referencia detectada', () {
    expect(hasRecipeCycle('s', const [self]), isTrue);
  });

  test('ciclo indirecto A->B->A detectado', () {
    expect(hasRecipeCycle('a', const [a, b]), isTrue);
    expect(hasRecipeCycle('b', const [a, b]), isTrue);
  });

  test('receta sin ciclos pasa', () {
    expect(hasRecipeCycle('d', const [d, c]), isFalse);
    expect(hasRecipeCycle('c', const [d, c]), isFalse);
  });

  test('material simple no genera ciclos', () {
    expect(hasRecipeCycle('c', const [c]), isFalse);
  });

  test('costo de preparado = suma de ingredientes', () {
    const salsa = RawMaterial(
        id: 'salsa',
        name: 'Salsa',
        unit: 'ml',
        recipe: [
          RecipeItem(materialId: 'jugo', quantity: 100),
          RecipeItem(materialId: 'chile', quantity: 10),
        ]);
    const jugo = RawMaterial(id: 'jugo', name: 'Jugo', unit: 'ml', unitCost: 0.5);
    const chile = RawMaterial(id: 'chile', name: 'Chile', unit: 'g', unitCost: 2.0);
    expect(recipeCost(salsa.recipe, const [jugo, chile]), closeTo(70.0, 0.0001));
    expect(salsa.isPrepared, isTrue);
  });
}