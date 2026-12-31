import '../models/raw_material.dart';

/// Costo de una receta por unidad de producto: suma de
/// (cantidad × costo por unidad base) de cada ingrediente.
double recipeCost(List<RecipeItem> recipe, List<RawMaterial> materials) {
  var total = 0.0;
  for (final item in recipe) {
    final m = _materialById(materials, item.materialId);
    total += (m?.unitCost ?? 0) * item.quantity;
  }
  return total;
}

RawMaterial? _materialById(List<RawMaterial> materials, String id) =>
    materials.where((m) => m.id == id).firstOrNull;

/// Detecta si [materialId] puede elaborarse sin usar otras materias primas
/// que terminen refiriéndose a sí misma (auto-referencia o ciclos A→B→A).
bool hasRecipeCycle(String materialId, List<RawMaterial> materials) {
  final visiting = <String>{};

  bool visit(String id) {
    if (visiting.contains(id)) return true;
    final m = _materialById(materials, id);
    if (m == null || m.recipe.isEmpty) return false;
    visiting.add(id);
    for (final item in m.recipe) {
      if (item.materialId == id || visit(item.materialId)) {
        return true;
      }
    }
    visiting.remove(id);
    return false;
  }

  return visit(materialId);
}

enum RecipeIssueKind { missingMaterial, invalidQuantity, insufficient }

/// Incidencia de un ingrediente para producir [units] unidades.
class RecipeIssue {
  final RecipeIssueKind kind;
  final String materialId;
  final String? materialName;
  final String unit;
  final double needed;
  final double available;

  const RecipeIssue({
    required this.kind,
    required this.materialId,
    this.materialName,
    this.unit = '',
    this.needed = 0,
    this.available = 0,
  });

  String get message {
    final name = materialName ?? 'Ingrediente eliminado';
    final need = needed == needed.roundToDouble()
        ? needed.toInt().toString()
        : needed.toStringAsFixed(2);
    return switch (kind) {
      RecipeIssueKind.missingMaterial =>
        '$name ya no existe en Materia Prima',
      RecipeIssueKind.invalidQuantity =>
        '$name tiene una cantidad inválida en la receta',
      RecipeIssueKind.insufficient =>
        '$name insuficiente: se necesitan $need $unit y solo hay '
            '${available == available.roundToDouble() ? available.toInt().toString() : available.toStringAsFixed(2)} $unit',
    };
  }
}

/// Evalúa la receta para [units] unidades del producto. La producción se
/// considera posible si no hay incidencias.
List<RecipeIssue> recipeIssues(
  List<RecipeItem> recipe,
  List<RawMaterial> materials, {
  double units = 1,
}) {
  if (recipe.isEmpty) {
    return const [];
  }
  final issues = <RecipeIssue>[];
  for (final item in recipe) {
    final m = _materialById(materials, item.materialId);
    if (m == null) {
      issues.add(RecipeIssue(
          kind: RecipeIssueKind.missingMaterial, materialId: item.materialId));
      continue;
    }
    if (item.quantity <= 0) {
      issues.add(RecipeIssue(
          kind: RecipeIssueKind.invalidQuantity,
          materialId: item.materialId,
          materialName: m.name));
      continue;
    }
    final needed = item.quantity * units;
    if (needed > m.currentStock) {
      issues.add(RecipeIssue(
        kind: RecipeIssueKind.insufficient,
        materialId: item.materialId,
        materialName: m.name,
        unit: m.unit,
        needed: needed,
        available: m.currentStock,
      ));
    }
  }
  return issues;
}