import 'dart:convert';

import '../models/product.dart';

/// Port de CartPersistence.kt: (de)serializa el carrito a JSON para que
/// sobreviva navegación, rotación y muerte del proceso.
class CartPersistence {
  static String toJson(List<CartItem> items) => jsonEncode([
        for (final item in items)
          {
            'quantity': item.quantity,
            'customPrice': item.customPrice,
            'product': _productToJson(item.product),
          }
      ]);

  static List<CartItem> fromJson(String json) {
    if (json.trim().isEmpty) return const [];
    try {
      final array = jsonDecode(json) as List;
      return array
          .whereType<Map<String, dynamic>>()
          .where((e) => e['product'] is Map<String, dynamic>)
          .map((e) => CartItem(
                product: _productFromJson(e['product'] as Map<String, dynamic>),
                quantity: (e['quantity'] as num?)?.toDouble() ?? 1.0,
                customPrice: (e['customPrice'] as num?)?.toDouble() ?? 0.0,
              ))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Refresca el carrito contra el inventario actual: conserva cantidad y
  /// precio manual, pero recoge renombres y precios nuevos. Los artículos
  /// cuyo producto ya no existe se conservan para no perder nada.
  static List<CartItem> reconcile(List<CartItem> items, List<Product> products) {
    if (items.isEmpty || products.isEmpty) return items;
    final byId = {for (final p in products) p.id: p};
    return items.map((item) {
      final current = byId[item.product.id];
      if (current == null) return item;
      final priceWasDefault = item.customPrice == item.product.salePrice;
      return CartItem(
        product: current,
        quantity: item.quantity,
        customPrice: priceWasDefault ? current.salePrice : item.customPrice,
      );
    }).toList();
  }

  static Map<String, dynamic> _productToJson(Product p) => {
        'id': p.id,
        'name': p.name,
        'barcode': p.barcode,
        'category': p.category,
        'costPrice': p.costPrice,
        'salePrice': p.salePrice,
        'currentStock': p.currentStock,
        'minStock': p.minStock,
        'unit': p.unit,
        'supplierId': p.supplierId,
        'isService': p.isService,
        'estimatedDuration': p.estimatedDuration,
        'warrantyText': p.warrantyText,
      };

  static Product _productFromJson(Map<String, dynamic> d) => Product(
        id: d['id'] as String? ?? '',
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
      );
}
