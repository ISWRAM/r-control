import 'package:cloud_firestore/cloud_firestore.dart';

/// PENDIENTE, RECIBIDO, CANCELADO
class PurchaseOrder {
  final String id;
  final String userId;
  final String supplierId;
  final String supplierName;
  final String orderNumber;
  final String itemsSummary;
  final double totalAmount;
  final String status;
  final String notes;
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  const PurchaseOrder({
    this.id = '',
    this.userId = '',
    this.supplierId = '',
    this.supplierName = '',
    this.orderNumber = '',
    this.itemsSummary = '',
    this.totalAmount = 0.0,
    this.status = 'PENDIENTE',
    this.notes = '',
    this.createdAt,
    this.updatedAt,
  });

  factory PurchaseOrder.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return PurchaseOrder(
      id: doc.id,
      userId: d['userId'] as String? ?? '',
      supplierId: d['supplierId'] as String? ?? '',
      supplierName: d['supplierName'] as String? ?? '',
      orderNumber: d['orderNumber'] as String? ?? '',
      itemsSummary: d['itemsSummary'] as String? ?? '',
      totalAmount: (d['totalAmount'] as num?)?.toDouble() ?? 0.0,
      status: d['status'] as String? ?? 'PENDIENTE',
      notes: d['notes'] as String? ?? '',
      createdAt: d['createdAt'] as Timestamp?,
      updatedAt: d['updatedAt'] as Timestamp?,
    );
  }

  factory PurchaseOrder.fromLocalJson(Map<String, dynamic> d) => PurchaseOrder(
        id: d['id'] as String? ?? '',
        userId: 'local_account',
        supplierId: d['supplierId'] as String? ?? '',
        supplierName: d['supplierName'] as String? ?? '',
        orderNumber: d['orderNumber'] as String? ?? '',
        itemsSummary: d['itemsSummary'] as String? ?? '',
        totalAmount: (d['totalAmount'] as num?)?.toDouble() ?? 0.0,
        status: d['status'] as String? ?? 'PENDIENTE',
        notes: d['notes'] as String? ?? '',
      );

  Map<String, dynamic> toMap() {
    final m = <String, dynamic>{
      'userId': userId,
      'supplierId': supplierId,
      'supplierName': supplierName,
      'orderNumber': orderNumber,
      'totalAmount': totalAmount,
      'status': status,
    };
    if (itemsSummary.isNotEmpty) m['itemsSummary'] = itemsSummary;
    if (notes.isNotEmpty) m['notes'] = notes;
    return m;
  }

  Map<String, dynamic> toLocalJson() => {
        'id': id,
        'supplierId': supplierId,
        'supplierName': supplierName,
        'orderNumber': orderNumber,
        'itemsSummary': itemsSummary,
        'totalAmount': totalAmount,
        'status': status,
        'notes': notes,
      };

  PurchaseOrder copyWith({String? id, String? userId}) =>
      PurchaseOrder(id: id ?? this.id, userId: userId ?? this.userId);
}
