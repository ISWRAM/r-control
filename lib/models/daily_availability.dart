import 'package:cloud_firestore/cloud_firestore.dart';

/// Disponibilidad diaria de un artículo para venta.
///
/// Por día (`dateKey` yyyy-MM-dd local) se marca qué productos y materia
/// prima vendible se ponen a la venta y en qué cantidad ([available]);
/// [remaining] baja con cada venta del día y es el tope que muestra el POS.
class DailyAvailability {
  final String id;
  final String userId;
  final String dateKey;
  final String targetType; // 'product' | 'material'
  final String targetId;
  final String targetName;
  final String unit;
  final double available;
  final double remaining;
  final Timestamp? updatedAt;

  const DailyAvailability({
    this.id = '',
    this.userId = '',
    required this.dateKey,
    required this.targetType,
    required this.targetId,
    required this.targetName,
    this.unit = '',
    this.available = 0.0,
    this.remaining = 0.0,
    this.updatedAt,
  });

  /// Id determinista para upsert idempotente y lookup rápido del día.
  static String buildId(String dateKey, String targetType, String targetId) =>
      [dateKey, targetType, targetId].join('__');

  factory DailyAvailability.fromSnapshot(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return DailyAvailability(
      id: doc.id,
      userId: d['userId'] as String? ?? '',
      dateKey: d['dateKey'] as String? ?? '',
      targetType: d['targetType'] as String? ?? 'product',
      targetId: d['targetId'] as String? ?? '',
      targetName: d['targetName'] as String? ?? '',
      unit: d['unit'] as String? ?? '',
      available: (d['available'] as num?)?.toDouble() ?? 0.0,
      remaining: (d['remaining'] as num?)?.toDouble() ?? 0.0,
      updatedAt: d['updatedAt'] as Timestamp?,
    );
  }

  factory DailyAvailability.fromLocalJson(Map<String, dynamic> d) =>
      DailyAvailability(
        id: d['id'] as String? ?? '',
        userId: 'local_account',
        dateKey: d['dateKey'] as String? ?? '',
        targetType: d['targetType'] as String? ?? 'product',
        targetId: d['targetId'] as String? ?? '',
        targetName: d['targetName'] as String? ?? '',
        unit: d['unit'] as String? ?? '',
        available: (d['available'] as num?)?.toDouble() ?? 0.0,
        remaining: (d['remaining'] as num?)?.toDouble() ?? 0.0,
      );

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'dateKey': dateKey,
        'targetType': targetType,
        'targetId': targetId,
        'targetName': targetName,
        'unit': unit,
        'available': available,
        'remaining': remaining,
      };

  Map<String, dynamic> toLocalJson() => {
        'id': id,
        'dateKey': dateKey,
        'targetType': targetType,
        'targetId': targetId,
        'targetName': targetName,
        'unit': unit,
        'available': available,
        'remaining': remaining,
      };

  DailyAvailability copyWith({
    String? id,
    double? remaining,
    double? available,
  }) =>
      DailyAvailability(
        id: id ?? this.id,
        userId: userId,
        dateKey: dateKey,
        targetType: targetType,
        targetId: targetId,
        targetName: targetName,
        unit: unit,
        available: available ?? this.available,
        remaining: remaining ?? this.remaining,
        updatedAt: updatedAt,
      );
}