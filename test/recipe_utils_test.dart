import 'package:flutter_test/flutter_test.dart';
import 'package:inpos/models/raw_material.dart';
import 'package:inpos/util/recipe_utils.dart';

void main() {
  const camaron = RawMaterial(id: 'm1', name: 'Camarón', unit: 'g', unitCost: 0.4, currentStock: 1000);
  const jugo = RawMaterial(id: 'm2', name: 'Jugo de limón', unit: 'ml', unitCost: 0.1, currentStock: 500);

  test('costo de receta = suma cantidad × costo unitario', () {
    const recipe = [
      RecipeItem(materialId: 'm1', quantity: 150),
      RecipeItem(materialId: 'm2', quantity: 50),
    ];
    expect(recipeCost(recipe, const [camaron, jugo]), closeTo(65.0, 0.0001));
  });

  test('ingrediente eliminado genera incidencia', () {
    const recipe = [RecipeItem(materialId: 'desaparecido', quantity: 10)];
    final issues = recipeIssues(recipe, const [camaron], units: 1);
    expect(issues.single.kind, RecipeIssueKind.missingMaterial);
  });

  test('cantidad inválida genera incidencia', () {
    const recipe = [RecipeItem(materialId: 'm1', quantity: 0)];
    final issues = recipeIssues(recipe, const [camaron], units: 1);
    expect(issues.single.kind, RecipeIssueKind.invalidQuantity);
  });

  test('stock insuficiente escala con las unidades', () {
    const recipe = [RecipeItem(materialId: 'm1', quantity: 150)];
    expect(recipeIssues(recipe, const [camaron], units: 5), isEmpty);
    final issues = recipeIssues(recipe, const [camaron], units: 7);
    expect(issues.single.kind, RecipeIssueKind.insufficient);
    expect(issues.single.needed, 1050);
  });

  test('receta vacía no genera incidencias', () {
    expect(recipeIssues(const [], const [camaron], units: 1), isEmpty);
  });
}