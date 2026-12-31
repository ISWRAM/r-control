import 'package:cloud_firestore/cloud_firestore.dart';

/// SERVICIOS, ALQUILER, NOMINA, MANTENIMIENTO, COMPRA_STOCK, OTROS
class Expense {
  final String id;
  final String userId;
  final String title;
  final String category;
  final double amount;
  final String notes;
  final Timestamp? createdAt;

  const Expense({
    this.id = '',
    this.userId = '',
    this.title = '',
    this.category = 'OTROS',
    this.amount = 0.0,
    this.notes = '',
    this.createdAt,
  });

  factory Expense.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Expense(
      id: doc.id,
      userId: d['userId'] as String? ?? '',
      title: d['title'] as String? ?? '',
      category: d['category'] as String? ?? 'OTROS',
      amount: (d['amount'] as num?)?.toDouble() ?? 0.0,
      notes: d['notes'] as String? ?? '',
      createdAt: d['createdAt'] as Timestamp?,
    );
  }

  factory Expense.fromLocalJson(Map<String, dynamic> d) => Expense(
        id: d['id'] as String? ?? '',
        userId: 'local_account',
        title: d['title'] as String? ?? '',
        category: d['category'] as String? ?? 'OTROS',
        amount: (d['amount'] as num?)?.toDouble() ?? 0.0,
        notes: d['notes'] as String? ?? '',
        createdAt: d['timeMillis'] != null
            ? Timestamp.fromMillisecondsSinceEpoch((d['timeMillis'] as num).toInt())
            : null,
      );

  Map<String, dynamic> toMap() {
    final m = <String, dynamic>{
      'userId': userId,
      'title': title,
      'category': category,
      'amount': amount,
    };
    if (notes.isNotEmpty) m['notes'] = notes;
    return m;
  }

  Map<String, dynamic> toLocalJson() => {
        'id': id,
        'title': title,
        'category': category,
        'amount': amount,
        'notes': notes,
        'timeMillis': createdAt?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch,
      };

  Expense copyWith({String? id, String? userId}) =>
      Expense(id: id ?? this.id, userId: userId ?? this.userId);
}
