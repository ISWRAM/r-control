import 'package:cloud_firestore/cloud_firestore.dart';

/// Materia prima para recetas (aguachiles, salsas, etc.).
///
/// El stock se guarda en la unidad base elegida: piezas (pza), gramos (g)
/// o mililitros (ml). [unitCost] es el costo por unidad base, calculado en
/// cada compra como totalCost / quantity.
class RawMaterial {
  final String id;
  final String userId;
  final String name;
  final String unit;
  final double currentStock;
  final double unitCost;
  final String supplierName;
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  const RawMaterial({
    this.id = '',
    this.userId = '',
    this.name = '',
    this.unit = 'g',
    this.currentStock = 0.0,
    this.unitCost = 0.0,
    this.supplierName = '',
    this.createdAt,
    this.updatedAt,
  });

  static const units = ['pza', 'g', 'ml'];

  factory RawMaterial.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return RawMaterial(
      id: doc.id,
      userId: d['userId'] as String? ?? '',
      name: d['name'] as String? ?? '',
      unit: d['unit'] as String? ?? 'g',
      currentStock: (d['currentStock'] as num?)?.toDouble() ?? 0.0,
      unitCost: (d['unitCost'] as num?)?.toDouble() ?? 0.0,
      supplierName: d['supplierName'] as String? ?? '',
      createdAt: d['createdAt'] as Timestamp?,
      updatedAt: d['updatedAt'] as Timestamp?,
    );
  }

  factory RawMaterial.fromLocalJson(Map<String, dynamic> d) => RawMaterial(
        id: d['id'] as String? ?? '',
        userId: 'local_account',
        name: d['name'] as String? ?? '',
        unit: d['unit'] as String? ?? 'g',
        currentStock: (d['currentStock'] as num?)?.toDouble() ?? 0.0,
        unitCost: (d['unitCost'] as num?)?.toDouble() ?? 0.0,
        supplierName: d['supplierName'] as String? ?? '',
      );

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'name': name,
        'unit': unit,
        'currentStock': currentStock,
        'unitCost': unitCost,
        if (supplierName.isNotEmpty) 'supplierName': supplierName,
      };

  Map<String, dynamic> toLocalJson() => {
        'id': id,
        'name': name,
        'unit': unit,
        'currentStock': currentStock,
        'unitCost': unitCost,
        'supplierName': supplierName,
      };

  RawMaterial copyWith({
    String? id,
    String? name,
    String? unit,
    double? currentStock,
    double? unitCost,
    String? supplierName,
  }) =>
      RawMaterial(
        id: id ?? this.id,
        userId: userId,
        name: name ?? this.name,
        unit: unit ?? this.unit,
        currentStock: currentStock ?? this.currentStock,
        unitCost: unitCost ?? this.unitCost,
        supplierName: supplierName ?? this.supplierName,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
}

/// Ingrediente de una receta: cantidad de materia prima (en su unidad base)
/// necesaria para producir UNA unidad del producto.
class RecipeItem {
  final String materialId;
  final double quantity;

  const RecipeItem({required this.materialId, required this.quantity});

  factory RecipeItem.fromJson(Map<String, dynamic> d) => RecipeItem(
        materialId: d['materialId'] as String? ?? '',
        quantity: (d['quantity'] as num?)?.toDouble() ?? 0.0,
      );

  Map<String, dynamic> toJson() =>
      {'materialId': materialId, 'quantity': quantity};
}
