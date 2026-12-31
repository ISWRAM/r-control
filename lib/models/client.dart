import 'package:cloud_firestore/cloud_firestore.dart';

class Client {
  final String id;
  final String userId;
  final String name;
  final String taxId;
  final String phone;
  final String email;
  final String address;
  final String notes;
  final double creditBalance;
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  const Client({
    this.id = '',
    this.userId = '',
    this.name = '',
    this.taxId = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.notes = '',
    this.creditBalance = 0.0,
    this.createdAt,
    this.updatedAt,
  });

  factory Client.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Client(
      id: doc.id,
      userId: d['userId'] as String? ?? '',
      name: d['name'] as String? ?? '',
      taxId: d['taxId'] as String? ?? '',
      phone: d['phone'] as String? ?? '',
      email: d['email'] as String? ?? '',
      address: d['address'] as String? ?? '',
      notes: d['notes'] as String? ?? '',
      creditBalance: (d['creditBalance'] as num?)?.toDouble() ?? 0.0,
      createdAt: d['createdAt'] as Timestamp?,
      updatedAt: d['updatedAt'] as Timestamp?,
    );
  }

  factory Client.fromLocalJson(Map<String, dynamic> d) => Client(
        id: d['id'] as String? ?? '',
        userId: 'local_account',
        name: d['name'] as String? ?? '',
        taxId: d['taxId'] as String? ?? '',
        phone: d['phone'] as String? ?? '',
        email: d['email'] as String? ?? '',
        address: d['address'] as String? ?? '',
        notes: d['notes'] as String? ?? '',
      );

  Map<String, dynamic> toMap() {
    final m = <String, dynamic>{
      'userId': userId,
      'name': name,
      'creditBalance': creditBalance,
    };
    if (taxId.isNotEmpty) m['taxId'] = taxId;
    if (phone.isNotEmpty) m['phone'] = phone;
    if (email.isNotEmpty) m['email'] = email;
    if (address.isNotEmpty) m['address'] = address;
    if (notes.isNotEmpty) m['notes'] = notes;
    return m;
  }

  Map<String, dynamic> toLocalJson() => {
        'id': id,
        'name': name,
        'taxId': taxId,
        'phone': phone,
        'email': email,
        'address': address,
        'notes': notes,
      };

  Client copyWith({String? id, String? userId, String? name}) =>
      Client(id: id ?? this.id, userId: userId ?? this.userId, name: name ?? this.name);
}
