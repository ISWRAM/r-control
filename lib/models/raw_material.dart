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
  final String barcode;
  final bool availableForSale;
  final double salePrice;
  final List<RecipeItem> recipe;
  final int shelfLifeDays;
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
    this.barcode = '',
    this.availableForSale = false,
    this.salePrice = 0.0,
    this.recipe = const [],
    this.shelfLifeDays = 0,
    this.createdAt,
    this.updatedAt,
  });

  static const units = ['pza', 'g', 'ml'];

  /// True si es un preparado elaborado con otras materias primas.
  bool get isPrepared => recipe.isNotEmpty;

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
      barcode: d['barcode'] as String? ?? '',
      availableForSale: d['availableForSale'] as bool? ?? false,
      salePrice: (d['salePrice'] as num?)?.toDouble() ?? 0.0,
      recipe: (d['recipe'] as List<dynamic>? ?? const [])
          .map((e) => RecipeItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      shelfLifeDays: (d['shelfLifeDays'] as num?)?.toInt() ?? 0,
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
        barcode: d['barcode'] as String? ?? '',
        availableForSale: d['availableForSale'] as bool? ?? false,
        salePrice: (d['salePrice'] as num?)?.toDouble() ?? 0.0,
        recipe: (d['recipe'] as List<dynamic>? ?? const [])
            .map((e) => RecipeItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        shelfLifeDays: (d['shelfLifeDays'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'name': name,
        'unit': unit,
        'currentStock': currentStock,
        'unitCost': unitCost,
        if (supplierName.isNotEmpty) 'supplierName': supplierName,
        if (barcode.isNotEmpty) 'barcode': barcode,
        'availableForSale': availableForSale,
        if (salePrice > 0) 'salePrice': salePrice,
        if (recipe.isNotEmpty) 'recipe': recipe.map((e) => e.toJson()).toList(),
        if (shelfLifeDays > 0) 'shelfLifeDays': shelfLifeDays,
      };

  Map<String, dynamic> toLocalJson() => {
        'id': id,
        'name': name,
        'unit': unit,
        'currentStock': currentStock,
        'unitCost': unitCost,
        'supplierName': supplierName,
        'barcode': barcode,
        'availableForSale': availableForSale,
        'salePrice': salePrice,
        'recipe': recipe.map((e) => e.toJson()).toList(),
        'shelfLifeDays': shelfLifeDays,
      };

  RawMaterial copyWith({
    String? id,
    String? name,
    String? unit,
    double? currentStock,
    double? unitCost,
    String? supplierName,
    String? barcode,
    bool? availableForSale,
    double? salePrice,
    List<RecipeItem>? recipe,
    int? shelfLifeDays,
  }) =>
      RawMaterial(
        id: id ?? this.id,
        userId: userId,
        name: name ?? this.name,
        unit: unit ?? this.unit,
        currentStock: currentStock ?? this.currentStock,
        unitCost: unitCost ?? this.unitCost,
        supplierName: supplierName ?? this.supplierName,
        barcode: barcode ?? this.barcode,
        availableForSale: availableForSale ?? this.availableForSale,
        salePrice: salePrice ?? this.salePrice,
        recipe: recipe ?? this.recipe,
        shelfLifeDays: shelfLifeDays ?? this.shelfLifeDays,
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
