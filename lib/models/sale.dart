import 'package:cloud_firestore/cloud_firestore.dart';

/// paymentMethod: EFECTIVO, TARJETA, TRANSFERENCIA, CREDITO
class Sale {
  final String id;
  final String userId;
  final String invoiceNumber;
  final String clientId;
  final String clientName;
  final String clientTaxId;
  final String itemsSummary;
  final double subtotal;
  final double tax;
  final double total;
  final String paymentMethod;
  final double amountPaid;
  final double changeAmount;
  final bool isInvoice;
  final bool isRefund;
  final String originalSaleId;
  final String refundReason;
  final String cardLast4;
  final String transferFolio;
  final Timestamp? createdAt;

  const Sale({
    this.id = '',
    this.userId = '',
    this.invoiceNumber = '',
    this.clientId = '',
    this.clientName = '',
    this.clientTaxId = '',
    this.itemsSummary = '',
    this.subtotal = 0.0,
    this.tax = 0.0,
    this.total = 0.0,
    this.paymentMethod = 'EFECTIVO',
    this.amountPaid = 0.0,
    this.changeAmount = 0.0,
    this.isInvoice = false,
    this.isRefund = false,
    this.originalSaleId = '',
    this.refundReason = '',
    this.cardLast4 = '',
    this.transferFolio = '',
    this.createdAt,
  });

  /// Espejo de DocumentSnapshot.toSale() en Kotlin.
  factory Sale.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Sale(
      id: doc.id,
      userId: d['userId'] as String? ?? '',
      invoiceNumber: d['invoiceNumber'] as String? ?? '',
      clientId: d['clientId'] as String? ?? '',
      clientName: d['clientName'] as String? ?? '',
      clientTaxId: d['clientTaxId'] as String? ?? '',
      itemsSummary: d['itemsSummary'] as String? ?? '',
      subtotal: (d['subtotal'] as num?)?.toDouble() ?? 0.0,
      tax: (d['tax'] as num?)?.toDouble() ?? 0.0,
      total: (d['total'] as num?)?.toDouble() ?? 0.0,
      paymentMethod: d['paymentMethod'] as String? ?? 'EFECTIVO',
      amountPaid: (d['amountPaid'] as num?)?.toDouble() ?? 0.0,
      changeAmount: (d['changeAmount'] as num?)?.toDouble() ?? 0.0,
      isInvoice: d['isInvoice'] as bool? ?? false,
      isRefund: d['isRefund'] as bool? ?? false,
      originalSaleId: d['originalSaleId'] as String? ?? '',
      refundReason: d['refundReason'] as String? ?? '',
      cardLast4: d['cardLast4'] as String? ?? '',
      transferFolio: d['transferFolio'] as String? ?? '',
      createdAt: d['createdAt'] as Timestamp?,
    );
  }

  factory Sale.fromLocalJson(Map<String, dynamic> d) => Sale(
        id: d['id'] as String? ?? '',
        userId: 'local_account',
        invoiceNumber: d['invoiceNumber'] as String? ?? '',
        clientId: d['clientId'] as String? ?? '',
        clientName: d['clientName'] as String? ?? '',
        clientTaxId: d['clientTaxId'] as String? ?? '',
        itemsSummary: d['itemsSummary'] as String? ?? '',
        subtotal: (d['subtotal'] as num?)?.toDouble() ?? 0.0,
        tax: (d['tax'] as num?)?.toDouble() ?? 0.0,
        total: (d['total'] as num?)?.toDouble() ?? 0.0,
        paymentMethod: d['paymentMethod'] as String? ?? 'EFECTIVO',
        amountPaid: (d['amountPaid'] as num?)?.toDouble() ?? 0.0,
        changeAmount: (d['changeAmount'] as num?)?.toDouble() ?? 0.0,
        isInvoice: d['isInvoice'] as bool? ?? false,
        isRefund: d['isRefund'] as bool? ?? false,
        originalSaleId: d['originalSaleId'] as String? ?? '',
        refundReason: d['refundReason'] as String? ?? '',
        cardLast4: d['cardLast4'] as String? ?? '',
        transferFolio: d['transferFolio'] as String? ?? '',
        createdAt: d['timeMillis'] != null
            ? Timestamp.fromMillisecondsSinceEpoch((d['timeMillis'] as num).toInt())
            : null,
      );

  Map<String, dynamic> toMap() {
    final m = <String, dynamic>{
      'userId': userId,
      'invoiceNumber': invoiceNumber,
      'subtotal': subtotal,
      'tax': tax,
      'total': total,
      'paymentMethod': paymentMethod,
      'amountPaid': amountPaid,
      'changeAmount': changeAmount,
      'isInvoice': isInvoice,
      'isRefund': isRefund,
    };
    if (clientId.isNotEmpty) m['clientId'] = clientId;
    if (clientName.isNotEmpty) m['clientName'] = clientName;
    if (clientTaxId.isNotEmpty) m['clientTaxId'] = clientTaxId;
    if (itemsSummary.isNotEmpty) m['itemsSummary'] = itemsSummary;
    if (originalSaleId.isNotEmpty) m['originalSaleId'] = originalSaleId;
    if (refundReason.isNotEmpty) m['refundReason'] = refundReason;
    if (cardLast4.isNotEmpty) m['cardLast4'] = cardLast4;
    if (transferFolio.isNotEmpty) m['transferFolio'] = transferFolio;
    return m;
  }

  Map<String, dynamic> toLocalJson() => {
        'id': id,
        'invoiceNumber': invoiceNumber,
        'clientId': clientId,
        'clientName': clientName,
        'clientTaxId': clientTaxId,
        'itemsSummary': itemsSummary,
        'subtotal': subtotal,
        'tax': tax,
        'total': total,
        'paymentMethod': paymentMethod,
        'amountPaid': amountPaid,
        'changeAmount': changeAmount,
        'isInvoice': isInvoice,
        'isRefund': isRefund,
        'originalSaleId': originalSaleId,
        'refundReason': refundReason,
        'cardLast4': cardLast4,
        'transferFolio': transferFolio,
        'timeMillis': createdAt?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch,
      };

  Sale copyWith({String? id, String? userId}) =>
      Sale(id: id ?? this.id, userId: userId ?? this.userId);
}
