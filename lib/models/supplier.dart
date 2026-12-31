import 'package:cloud_firestore/cloud_firestore.dart';

class Supplier {
  final String id;
  final String userId;
  final String name;
  final String contactName;
  final String phone;
  final String email;
  final String address;
  final String suppliedProductNames;
  final String notes;
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  const Supplier({
    this.id = '',
    this.userId = '',
    this.name = '',
    this.contactName = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.suppliedProductNames = '',
    this.notes = '',
    this.createdAt,
    this.updatedAt,
  });

  factory Supplier.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Supplier(
      id: doc.id,
      userId: d['userId'] as String? ?? '',
      name: d['name'] as String? ?? '',
      contactName: d['contactName'] as String? ?? '',
      phone: d['phone'] as String? ?? '',
      email: d['email'] as String? ?? '',
      address: d['address'] as String? ?? '',
      suppliedProductNames: d['suppliedProductNames'] as String? ?? '',
      notes: d['notes'] as String? ?? '',
      createdAt: d['createdAt'] as Timestamp?,
      updatedAt: d['updatedAt'] as Timestamp?,
    );
  }

  factory Supplier.fromLocalJson(Map<String, dynamic> d) => Supplier(
        id: d['id'] as String? ?? '',
        userId: 'local_account',
        name: d['name'] as String? ?? '',
        contactName: d['contactName'] as String? ?? '',
        phone: d['phone'] as String? ?? '',
        email: d['email'] as String? ?? '',
        address: d['address'] as String? ?? '',
        suppliedProductNames: d['suppliedProductNames'] as String? ?? '',
        notes: d['notes'] as String? ?? '',
      );

  Map<String, dynamic> toMap() {
    final m = <String, dynamic>{'userId': userId, 'name': name};
    if (contactName.isNotEmpty) m['contactName'] = contactName;
    if (phone.isNotEmpty) m['phone'] = phone;
    if (email.isNotEmpty) m['email'] = email;
    if (address.isNotEmpty) m['address'] = address;
    if (suppliedProductNames.isNotEmpty) m['suppliedProductNames'] = suppliedProductNames;
    if (notes.isNotEmpty) m['notes'] = notes;
    return m;
  }

  Map<String, dynamic> toLocalJson() => {
        'id': id,
        'name': name,
        'contactName': contactName,
        'phone': phone,
        'email': email,
        'address': address,
        'suppliedProductNames': suppliedProductNames,
        'notes': notes,
      };

  Supplier copyWith({String? id, String? userId}) =>
      Supplier(id: id ?? this.id, userId: userId ?? this.userId);
}
