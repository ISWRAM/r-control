import 'package:cloud_firestore/cloud_firestore.dart';

/// Lote de producción: registra una cantidad fabricada de un preparado
/// (materia prima compuesta) o de un producto con receta, con su
/// caducidad para los perecederos.
///
/// [remaining] inicia igual a [quantity] y baja con cada descarte parcial;
/// el stock del objetivo se descuenta en el mismo momento. `discarded=true`
/// cuando `remaining <= 0`.
class ProductionBatch {
  final String id;
  final String userId;
  final String targetType; // 'material' | 'product'
  final String targetId;
  final String targetName;
  final double quantity;
  final double remaining;
  final String unit;
  final Timestamp? producedAt;
  final Timestamp? expiresAt;
  final bool discarded;
  final Timestamp? discardedAt;

  const ProductionBatch({
    this.id = '',
    this.userId = '',
    required this.targetType,
    required this.targetId,
    required this.targetName,
    required this.quantity,
    this.remaining = 0,
    this.unit = '',
    this.producedAt,
    this.expiresAt,
    this.discarded = false,
    this.discardedAt,
  });

  factory ProductionBatch.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return ProductionBatch(
      id: doc.id,
      userId: d['userId'] as String? ?? '',
      targetType: d['targetType'] as String? ?? 'material',
      targetId: d['targetId'] as String? ?? '',
      targetName: d['targetName'] as String? ?? '',
      quantity: (d['quantity'] as num?)?.toDouble() ?? 0.0,
      remaining: (d['remaining'] as num?)?.toDouble() ?? 0.0,
      unit: d['unit'] as String? ?? '',
      producedAt: d['producedAt'] as Timestamp?,
      expiresAt: d['expiresAt'] as Timestamp?,
      discarded: d['discarded'] as bool? ?? false,
      discardedAt: d['discardedAt'] as Timestamp?,
    );
  }

  factory ProductionBatch.fromLocalJson(Map<String, dynamic> d) => ProductionBatch(
        id: d['id'] as String? ?? '',
        userId: 'local_account',
        targetType: d['targetType'] as String? ?? 'material',
        targetId: d['targetId'] as String? ?? '',
        targetName: d['targetName'] as String? ?? '',
        quantity: (d['quantity'] as num?)?.toDouble() ?? 0.0,
        remaining: (d['remaining'] as num?)?.toDouble() ?? 0.0,
        unit: d['unit'] as String? ?? '',
        producedAt: d['producedAtMillis'] != null
            ? Timestamp.fromMillisecondsSinceEpoch(
                (d['producedAtMillis'] as num).toInt())
            : null,
        expiresAt: d['expiresAtMillis'] != null
            ? Timestamp.fromMillisecondsSinceEpoch(
                (d['expiresAtMillis'] as num).toInt())
            : null,
        discarded: d['discarded'] as bool? ?? false,
        discardedAt: d['discardedAtMillis'] != null
            ? Timestamp.fromMillisecondsSinceEpoch(
                (d['discardedAtMillis'] as num).toInt())
            : null,
      );

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'targetType': targetType,
        'targetId': targetId,
        'targetName': targetName,
        'quantity': quantity,
        'remaining': remaining,
        'unit': unit,
        'discarded': discarded,
        if (producedAt != null) 'producedAt': producedAt,
        if (expiresAt != null) 'expiresAt': expiresAt,
        if (discardedAt != null) 'discardedAt': discardedAt,
      };

  Map<String, dynamic> toLocalJson() => {
        'id': id,
        'targetType': targetType,
        'targetId': targetId,
        'targetName': targetName,
        'quantity': quantity,
        'remaining': remaining,
        'unit': unit,
        'discarded': discarded,
        'producedAtMillis': producedAt?.millisecondsSinceEpoch,
        'expiresAtMillis': expiresAt?.millisecondsSinceEpoch,
        'discardedAtMillis': discardedAt?.millisecondsSinceEpoch,
      };

  ProductionBatch copyWith({
    String? id,
    double? remaining,
    bool? discarded,
    Timestamp? discardedAt,
  }) =>
      ProductionBatch(
        id: id ?? this.id,
        userId: userId,
        targetType: targetType,
        targetId: targetId,
        targetName: targetName,
        quantity: quantity,
        remaining: remaining ?? this.remaining,
        unit: unit,
        producedAt: producedAt,
        expiresAt: expiresAt,
        discarded: discarded ?? this.discarded,
        discardedAt: discardedAt ?? this.discardedAt,
      );
}