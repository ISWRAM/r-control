import 'package:cloud_firestore/cloud_firestore.dart';

import 'raw_material.dart';

/// Equivalente a data/model/Product.kt.
/// Los nombres de campo deben coincidir exactamente con el toMap() de Kotlin.
class Product {
  final String id;
  final String userId;
  final String name;
  final String barcode;
  final String category;
  final double costPrice;
  final double salePrice;
  final double currentStock;
  final double minStock;
  final String unit;
  final String supplierId;
  final bool isService;
  final String estimatedDuration;
  final String warrantyText;
  final List<RecipeItem> recipe;
  final bool madeToOrder;
  final int shelfLifeDays;
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  const Product({
    this.id = '',
    this.userId = '',
    this.name = '',
    this.barcode = '',
    this.category = 'General',
    this.costPrice = 0.0,
    this.salePrice = 0.0,
    this.currentStock = 0.0,
    this.minStock = 5.0,
    this.unit = 'pza',
    this.supplierId = '',
    this.isService = false,
    this.estimatedDuration = '',
    this.warrantyText = '',
    this.recipe = const [],
    this.madeToOrder = false,
    this.shelfLifeDays = 0,
    this.createdAt,
    this.updatedAt,
  });

  bool get isLowStock => !isService && !madeToOrder && currentStock <= minStock;

  /// Espejo de DocumentSnapshot.toProduct() en Kotlin (mapeo explícito).
  factory Product.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Product(
      id: doc.id,
      userId: d['userId'] as String? ?? '',
      name: d['name'] as String? ?? '',
      barcode: d['barcode'] as String? ?? '',
      category: d['category'] as String? ?? 'General',
      costPrice: (d['costPrice'] as num?)?.toDouble() ?? 0.0,
      salePrice: (d['salePrice'] as num?)?.toDouble() ?? 0.0,
      currentStock: (d['currentStock'] as num?)?.toDouble() ?? 0.0,
      minStock: (d['minStock'] as num?)?.toDouble() ?? 5.0,
      unit: d['unit'] as String? ?? 'pza',
      supplierId: d['supplierId'] as String? ?? '',
      isService: d['isService'] as bool? ?? false,
      estimatedDuration: d['estimatedDuration'] as String? ?? '',
      warrantyText: d['warrantyText'] as String? ?? '',
      recipe: (d['recipe'] as List<dynamic>? ?? const [])
          .map((e) => RecipeItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      madeToOrder: d['madeToOrder'] as bool? ?? false,
      shelfLifeDays: (d['shelfLifeDays'] as num?)?.toInt() ?? 0,
      createdAt: d['createdAt'] as Timestamp?,
      updatedAt: d['updatedAt'] as Timestamp?,
    );
  }

  /// Espejo de Product.fromJson usado por el archivo local.
  factory Product.fromLocalJson(Map<String, dynamic> d) => Product(
        id: d['id'] as String? ?? '',
        userId: 'local_account',
        name: d['name'] as String? ?? '',
        barcode: d['barcode'] as String? ?? '',
        category: d['category'] as String? ?? 'General',
        costPrice: (d['costPrice'] as num?)?.toDouble() ?? 0.0,
        salePrice: (d['salePrice'] as num?)?.toDouble() ?? 0.0,
        currentStock: (d['currentStock'] as num?)?.toDouble() ?? 0.0,
        minStock: (d['minStock'] as num?)?.toDouble() ?? 5.0,
        unit: d['unit'] as String? ?? 'pza',
        supplierId: d['supplierId'] as String? ?? '',
        isService: d['isService'] as bool? ?? false,
        estimatedDuration: d['estimatedDuration'] as String? ?? '',
        warrantyText: d['warrantyText'] as String? ?? '',
        recipe: (d['recipe'] as List<dynamic>? ?? const [])
            .map((e) => RecipeItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        madeToOrder: d['madeToOrder'] as bool? ?? false,
        shelfLifeDays: (d['shelfLifeDays'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toMap() {
    final m = <String, dynamic>{
      'userId': userId,
      'name': name,
      'category': category,
      'costPrice': costPrice,
      'salePrice': salePrice,
      'currentStock': currentStock,
      'minStock': minStock,
      'unit': unit,
      'isService': isService,
    };
    if (barcode.isNotEmpty) m['barcode'] = barcode;
    if (supplierId.isNotEmpty) m['supplierId'] = supplierId;
    if (estimatedDuration.isNotEmpty) m['estimatedDuration'] = estimatedDuration;
    if (warrantyText.isNotEmpty) m['warrantyText'] = warrantyText;
    if (recipe.isNotEmpty) m['recipe'] = recipe.map((e) => e.toJson()).toList();
    if (madeToOrder) m['madeToOrder'] = true;
    if (shelfLifeDays > 0) m['shelfLifeDays'] = shelfLifeDays;
    return m;
  }

  /// Formato del archivo local invenstock_local_data.json.
  Map<String, dynamic> toLocalJson() => {
        'id': id,
        'name': name,
        'barcode': barcode,
        'category': category,
        'costPrice': costPrice,
        'salePrice': salePrice,
        'currentStock': currentStock,
        'minStock': minStock,
        'unit': unit,
        'supplierId': supplierId,
        'isService': isService,
        'estimatedDuration': estimatedDuration,
        'warrantyText': warrantyText,
        'recipe': recipe.map((e) => e.toJson()).toList(),
        'madeToOrder': madeToOrder,
        'shelfLifeDays': shelfLifeDays,
      };

  Product copyWith({
    String? id,
    String? userId,
    String? name,
    String? barcode,
    String? category,
    double? costPrice,
    double? salePrice,
    double? currentStock,
    double? minStock,
    String? unit,
    String? supplierId,
    bool? isService,
    String? estimatedDuration,
    String? warrantyText,
    List<RecipeItem>? recipe,
    bool? madeToOrder,
    int? shelfLifeDays,
    Timestamp? createdAt,
    Timestamp? updatedAt,
  }) =>
      Product(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        name: name ?? this.name,
        barcode: barcode ?? this.barcode,
        category: category ?? this.category,
        costPrice: costPrice ?? this.costPrice,
        salePrice: salePrice ?? this.salePrice,
        currentStock: currentStock ?? this.currentStock,
        minStock: minStock ?? this.minStock,
        unit: unit ?? this.unit,
        supplierId: supplierId ?? this.supplierId,
        isService: isService ?? this.isService,
        estimatedDuration: estimatedDuration ?? this.estimatedDuration,
        warrantyText: warrantyText ?? this.warrantyText,
        recipe: recipe ?? this.recipe,
        madeToOrder: madeToOrder ?? this.madeToOrder,
        shelfLifeDays: shelfLifeDays ?? this.shelfLifeDays,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

/// Equivalente a CartItem en Product.kt.
class CartItem {
  final Product product;
  final double quantity;
  final double customPrice;

  CartItem({required this.product, required this.quantity, double? customPrice})
      : customPrice = customPrice ?? product.salePrice;

  double get subtotal => quantity * customPrice;
}
