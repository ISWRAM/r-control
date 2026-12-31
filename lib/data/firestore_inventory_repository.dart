import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_settings.dart';
import '../models/client.dart';
import '../models/daily_availability.dart';
import '../models/expense.dart';
import '../models/product.dart';
import '../models/production_batch.dart';
import '../models/purchase_order.dart';
import '../models/raw_material.dart';
import '../models/sale.dart';
import '../models/supplier.dart';
import 'inventory_repository.dart';
import '../util/daily_utils.dart';

/// Port de InventoryRepository.kt.
/// Usa la base de datos por defecto: la base nombrada de AI Studio nunca existió
/// en el proyecto real de Firebase (ver AGENTS.md del repo Android).
class FirestoreInventoryRepository implements InventoryRepository {
  final FirebaseFirestore db;
  final FirebaseAuth auth;

  FirestoreInventoryRepository({FirebaseFirestore? firestore, FirebaseAuth? firebaseAuth})
      : db = firestore ?? FirebaseFirestore.instance,
        auth = firebaseAuth ?? FirebaseAuth.instance;

  String requireUserId() {
    final uid = auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('User must be signed in with Google before accessing Firestore.');
    }
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _col(String uid, String name) =>
      db.collection('users').doc(uid).collection(name);

  /// set+merge verificando existencia: update() falla con NOT_FOUND si el doc no existe.
  Future<String> _upsert(
    DocumentReference<Map<String, dynamic>> docRef,
    Map<String, dynamic> payload,
    bool idWasProvided,
  ) async {
    final isNew = !idWasProvided || !(await docRef.get()).exists;
    final data = Map<String, dynamic>.from(payload);
    if (isNew) data['createdAt'] = FieldValue.serverTimestamp();
    data['updatedAt'] = FieldValue.serverTimestamp();
    await docRef.set(data, SetOptions(merge: true));
    return docRef.id;
  }

  // -------------------------------------------------------------
  // Products
  // -------------------------------------------------------------
  @override
  Stream<List<Product>> observeProducts() {
    final uid = requireUserId();
    return _col(uid, 'products')
        .snapshots()
        .map((s) => s.docs.map(Product.fromSnapshot).toList());
  }

  @override
  Future<String> saveProduct(Product product) async {
    final uid = requireUserId();
    final col = _col(uid, 'products');
    final isNew = product.id.isEmpty;
    final docRef = isNew ? col.doc() : col.doc(product.id);
    final map = product.toMap()..['userId'] = uid;
    await _upsert(docRef, map, !isNew);
    return docRef.id;
  }

  @override
  Future<void> updateStock(String productId, double newStock) async {
    final uid = requireUserId();
    await _col(uid, 'products').doc(productId).update({
      'currentStock': newStock,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> deleteProduct(String productId) async {
    final uid = requireUserId();
    await _col(uid, 'products').doc(productId).delete();
  }

  // -------------------------------------------------------------
  // Clients
  // -------------------------------------------------------------
  @override
  Stream<List<Client>> observeClients() {
    final uid = requireUserId();
    return _col(uid, 'clients')
        .snapshots()
        .map((s) => s.docs.map(Client.fromSnapshot).toList());
  }

  @override
  Future<String> saveClient(Client client) async {
    final uid = requireUserId();
    final col = _col(uid, 'clients');
    final isNew = client.id.isEmpty;
    final docRef = isNew ? col.doc() : col.doc(client.id);
    final map = client.toMap()..['userId'] = uid;
    await _upsert(docRef, map, !isNew);
    return docRef.id;
  }

  @override
  Future<void> deleteClient(String clientId) async {
    final uid = requireUserId();
    await _col(uid, 'clients').doc(clientId).delete();
  }

  // -------------------------------------------------------------
  // Suppliers
  // -------------------------------------------------------------
  @override
  Stream<List<Supplier>> observeSuppliers() {
    final uid = requireUserId();
    return _col(uid, 'suppliers')
        .snapshots()
        .map((s) => s.docs.map(Supplier.fromSnapshot).toList());
  }

  @override
  Future<String> saveSupplier(Supplier supplier) async {
    final uid = requireUserId();
    final col = _col(uid, 'suppliers');
    final isNew = supplier.id.isEmpty;
    final docRef = isNew ? col.doc() : col.doc(supplier.id);
    final map = supplier.toMap()..['userId'] = uid;
    await _upsert(docRef, map, !isNew);
    return docRef.id;
  }

  @override
  Future<void> deleteSupplier(String supplierId) async {
    final uid = requireUserId();
    await _col(uid, 'suppliers').doc(supplierId).delete();
  }

  // -------------------------------------------------------------
  // Purchase Orders
  // -------------------------------------------------------------
  @override
  Stream<List<PurchaseOrder>> observePurchaseOrders() {
    final uid = requireUserId();
    return _col(uid, 'purchaseOrders')
        .snapshots()
        .map((s) => s.docs.map(PurchaseOrder.fromSnapshot).toList());
  }

  @override
  Future<String> savePurchaseOrder(PurchaseOrder order) async {
    final uid = requireUserId();
    final col = _col(uid, 'purchaseOrders');
    final isNew = order.id.isEmpty;
    final docRef = isNew ? col.doc() : col.doc(order.id);
    final map = order.toMap()..['userId'] = uid;
    await _upsert(docRef, map, !isNew);
    return docRef.id;
  }

  @override
  Future<void> updateOrderStatus(String orderId, String newStatus) async {
    final uid = requireUserId();
    await _col(uid, 'purchaseOrders').doc(orderId).update({
      'status': newStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> deletePurchaseOrder(String orderId) async {
    final uid = requireUserId();
    await _col(uid, 'purchaseOrders').doc(orderId).delete();
  }

  // -------------------------------------------------------------
  // Sales and Invoices
  // -------------------------------------------------------------
  @override
  Stream<List<Sale>> observeSales() {
    final uid = requireUserId();
    return _col(uid, 'sales')
        .snapshots()
        .map((s) => s.docs.map(Sale.fromSnapshot).toList());
  }

  @override
  Future<String> recordSale(
      Sale sale, List<CartItem> cartItems,
      {List<DailyAvailability> daily = const []}) async {
    final uid = requireUserId();
    final saleDoc = _col(uid, 'sales').doc();
    final payload = sale.toMap()
      ..['userId'] = uid
      ..['createdAt'] = FieldValue.serverTimestamp();
    await saleDoc.set(payload);

    final now = DateTime.now();
    final todayKey = todayDateKey(now);
    // Artículos marcados hoy: solo consumen la disponibilidad del día.
    // El resto conserva el descuento de stock (bienes físicos, no servicios).
    final productsCol = _col(uid, 'products');
    final materialsCol = _col(uid, 'rawMaterials');
    for (final item in cartItems) {
      if (item.product.id.isNotEmpty && !item.product.isService) {
        final isMaterial = item.product.id.startsWith('rm_');
        final targetType = isMaterial ? 'material' : 'product';
        final targetId =
            isMaterial ? item.product.id.substring(3) : item.product.id;
        if (shouldConsumeAvailability(daily, now, targetType, targetId)) {
          await consumeDailyAvailability(
              targetType, targetId, item.quantity, todayKey);
          continue;
        }
        final newStock = (item.product.currentStock - item.quantity);
        if (isMaterial) {
          await materialsCol.doc(targetId).update({
            'currentStock': newStock < 0 ? 0.0 : newStock,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } else {
          await productsCol.doc(targetId).update({
            'currentStock': newStock < 0 ? 0.0 : newStock,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }
    }
    return saleDoc.id;
  }

  @override
  Future<String> recordRefund(
    Sale refundSale,
    List<({Product product, double quantity})> returnedItems,
  ) async {
    final uid = requireUserId();
    final refundDoc = _col(uid, 'sales').doc();
    final payload = refundSale.toMap()
      ..['userId'] = uid
      ..['createdAt'] = FieldValue.serverTimestamp();
    await refundDoc.set(payload);

    final productsCol = _col(uid, 'products');
    for (final item in returnedItems) {
      if (item.product.id.isNotEmpty) {
        await productsCol.doc(item.product.id).update({
          'currentStock': item.product.currentStock + item.quantity,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }
    return refundDoc.id;
  }

  // -------------------------------------------------------------
  // Expenses
  // -------------------------------------------------------------
  @override
  Stream<List<Expense>> observeExpenses() {
    final uid = requireUserId();
    return _col(uid, 'expenses')
        .snapshots()
        .map((s) => s.docs.map(Expense.fromSnapshot).toList());
  }

  @override
  Future<String> saveExpense(Expense expense) async {
    final uid = requireUserId();
    final col = _col(uid, 'expenses');
    final isNew = expense.id.isEmpty;
    final docRef = isNew ? col.doc() : col.doc(expense.id);
    final map = expense.toMap()..['userId'] = uid;
    await _upsert(docRef, map, !isNew);
    return docRef.id;
  }

  @override
  Future<void> deleteExpense(String expenseId) async {
    final uid = requireUserId();
    await _col(uid, 'expenses').doc(expenseId).delete();
  }

  // -------------------------------------------------------------
  // Raw materials & recipes
  // -------------------------------------------------------------
  @override
  Stream<List<RawMaterial>> observeRawMaterials() {
    final uid = requireUserId();
    return _col(uid, 'rawMaterials')
        .snapshots()
        .map((s) => s.docs.map(RawMaterial.fromSnapshot).toList());
  }

  @override
  Future<String> saveRawMaterial(RawMaterial material) async {
    final uid = requireUserId();
    final col = _col(uid, 'rawMaterials');
    final isNew = material.id.isEmpty;
    final docRef = isNew ? col.doc() : col.doc(material.id);
    final map = material.toMap()..['userId'] = uid;
    await _upsert(docRef, map, !isNew);
    return docRef.id;
  }

  @override
  Future<void> deleteRawMaterial(String materialId) async {
    final uid = requireUserId();
    await _col(uid, 'rawMaterials').doc(materialId).delete();
  }

  @override
  Future<void> purchaseRawMaterial(
      RawMaterial material, double quantity, double totalCost) async {
    final uid = requireUserId();
    await _col(uid, 'rawMaterials').doc(material.id).update({
      'currentStock': material.currentStock + quantity,
      'unitCost': quantity > 0 ? totalCost / quantity : material.unitCost,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> produceBatch(
      Product product, List<RawMaterial> materials, double units) async {
    final uid = requireUserId();
    for (final item in product.recipe) {
      final m = materials.where((x) => x.id == item.materialId).firstOrNull;
      if (m == null) continue;
      final used = item.quantity * units;
      await _col(uid, 'rawMaterials').doc(m.id).update({
        'currentStock': (m.currentStock - used).clamp(0.0, double.infinity),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await _col(uid, 'products').doc(product.id).update({
      'currentStock': product.currentStock + units,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (product.recipe.isNotEmpty) {
      await addProductionBatch(_newBatch(
        targetType: 'product',
        targetId: product.id,
        targetName: product.name,
        quantity: units,
        unit: product.unit,
        shelfLifeDays: product.shelfLifeDays,
      ));
    }
  }

  // -------------------------------------------------------------
  // Production batches
  // -------------------------------------------------------------
  ProductionBatch _newBatch({
    required String targetType,
    required String targetId,
    required String targetName,
    required double quantity,
    required String unit,
    required int shelfLifeDays,
  }) {
    final now = Timestamp.now();
    return ProductionBatch(
      targetType: targetType,
      targetId: targetId,
      targetName: targetName,
      quantity: quantity,
      remaining: quantity,
      unit: unit,
      producedAt: now,
      expiresAt: shelfLifeDays > 0
          ? Timestamp.fromMillisecondsSinceEpoch(
              now.millisecondsSinceEpoch + shelfLifeDays * 86400000)
          : null,
    );
  }

  @override
  Stream<List<ProductionBatch>> observeProductionBatches() {
    final uid = requireUserId();
    return _col(uid, 'productionBatches')
        .snapshots()
        .map((s) => s.docs.map(ProductionBatch.fromSnapshot).toList());
  }

  @override
  Future<void> addProductionBatch(ProductionBatch batch) async {
    final uid = requireUserId();
    await _col(uid, 'productionBatches').doc().set(
          batch.toMap()
            ..['userId'] = uid
            ..['producedAt'] = batch.producedAt ?? Timestamp.now(),
        );
  }

  @override
  Future<void> discardBatch(ProductionBatch batch, double quantity) async {
    final uid = requireUserId();
    final newRemaining = (batch.remaining - quantity).clamp(0.0, double.infinity);
    final fullyDiscarded = newRemaining <= 0;
    await _col(uid, 'productionBatches').doc(batch.id).update({
      'remaining': newRemaining,
      'discarded': fullyDiscarded,
      'discardedAt': fullyDiscarded ? Timestamp.now() : batch.discardedAt,
    });
    if (batch.targetType == 'material') {
      final m = await _col(uid, 'rawMaterials').doc(batch.targetId).get();
      if (m.exists) {
        final stock = (m.data()?['currentStock'] as num?)?.toDouble() ?? 0;
        await _col(uid, 'rawMaterials').doc(batch.targetId).update({
          'currentStock': (stock - quantity).clamp(0.0, double.infinity),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } else {
      final p = await _col(uid, 'products').doc(batch.targetId).get();
      if (p.exists) {
        final stock = (p.data()?['currentStock'] as num?)?.toDouble() ?? 0;
        await _col(uid, 'products').doc(batch.targetId).update({
          'currentStock': (stock - quantity).clamp(0.0, double.infinity),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }
  }

  @override
  Future<void> produceMaterialBatch(
      RawMaterial material, List<RawMaterial> materials, double units) async {
    final uid = requireUserId();
    for (final item in material.recipe) {
      final m = materials.where((x) => x.id == item.materialId).firstOrNull;
      if (m == null) continue;
      final used = item.quantity * units;
      await _col(uid, 'rawMaterials').doc(m.id).update({
        'currentStock': (m.currentStock - used).clamp(0.0, double.infinity),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await _col(uid, 'rawMaterials').doc(material.id).update({
      'currentStock': material.currentStock + units,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await addProductionBatch(_newBatch(
      targetType: 'material',
      targetId: material.id,
      targetName: material.name,
      quantity: units,
      unit: material.unit,
      shelfLifeDays: material.shelfLifeDays,
    ));
  }

  // -------------------------------------------------------------
  // Daily availability
  // -------------------------------------------------------------
  @override
  Stream<List<DailyAvailability>> observeDailyAvailability() {
    final uid = requireUserId();
    return _col(uid, 'dailyAvailability')
        .snapshots()
        .map((s) => s.docs.map(DailyAvailability.fromSnapshot).toList());
  }

  @override
  Future<void> saveDailyAvailability(DailyAvailability entry) async {
    final uid = requireUserId();
    final id = entry.id.isEmpty
        ? DailyAvailability.buildId(entry.dateKey, entry.targetType, entry.targetId)
        : entry.id;
    await _col(uid, 'dailyAvailability').doc(id).set(
          entry.toMap()
            ..['userId'] = uid
            ..['remaining'] = entry.available
            ..['updatedAt'] = FieldValue.serverTimestamp(),
        );
  }

  @override
  Future<void> deleteDailyAvailability(String id) async {
    final uid = requireUserId();
    await _col(uid, 'dailyAvailability').doc(id).delete();
  }

  @override
  Future<void> consumeDailyAvailability(
      String targetType, String targetId, double quantity, String dateKey) async {
    final uid = requireUserId();
    final id = DailyAvailability.buildId(dateKey, targetType, targetId);
    final ref = _col(uid, 'dailyAvailability').doc(id);
    final doc = await ref.get();
    if (!doc.exists) return;
    final current = (doc.data()?['remaining'] as num?)?.toDouble() ?? 0;
    await ref.update({
      'remaining': consumeRemaining(current, quantity),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // -------------------------------------------------------------
  // Settings
  // -------------------------------------------------------------
  @override
  Stream<AppSettings> observeSettings() {
    final uid = requireUserId();
    return _col(uid, 'settings').doc('config').snapshots().map(
          (doc) =>
              doc.exists ? AppSettings.fromSnapshot(doc) : AppSettings(userId: uid),
        );
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    final uid = requireUserId();
    final payload = settings.toMap()
      ..['userId'] = uid
      ..['updatedAt'] = FieldValue.serverTimestamp();
    await _col(uid, 'settings').doc('config').set(payload);
  }

  // -------------------------------------------------------------
  // Migration: local -> cloud
  // -------------------------------------------------------------
  /// Escribe todas las colecciones preservando los IDs locales.
  /// No toca stock ni folios: es una copia directa para migrar una
  /// cuenta local a Firestore tras iniciar sesión con Google.
  Future<void> importAll({
    List<Product> products = const [],
    List<Client> clients = const [],
    List<Supplier> suppliers = const [],
    List<PurchaseOrder> purchaseOrders = const [],
    List<Sale> sales = const [],
    List<Expense> expenses = const [],
    List<RawMaterial> rawMaterials = const [],
    List<ProductionBatch> productionBatches = const [],
    List<DailyAvailability> dailyAvailability = const [],
    AppSettings? settings,
  }) async {
    final uid = requireUserId();
    var batch = db.batch();
    var ops = 0;

    Future<void> flush() async {
      if (ops > 0) {
        await batch.commit();
        batch = db.batch();
        ops = 0;
      }
    }

    void put(String col, String id, Map<String, dynamic> data) {
      final ref = _col(uid, col).doc(id.isEmpty ? null : id);
      batch.set(ref, data, SetOptions(merge: true));
      ops++;
    }

    for (final p in products) {
      put('products', p.id, p.toMap()..['userId'] = uid);
      if (ops >= 400) await flush();
    }
    for (final c in clients) {
      put('clients', c.id, c.toMap()..['userId'] = uid);
      if (ops >= 400) await flush();
    }
    for (final s in suppliers) {
      put('suppliers', s.id, s.toMap()..['userId'] = uid);
      if (ops >= 400) await flush();
    }
    for (final o in purchaseOrders) {
      put('purchaseOrders', o.id, o.toMap()..['userId'] = uid);
      if (ops >= 400) await flush();
    }
    for (final s in sales) {
      put('sales', s.id, s.toMap()..['userId'] = uid);
      if (ops >= 400) await flush();
    }
    for (final e in expenses) {
      put('expenses', e.id, e.toMap()..['userId'] = uid);
      if (ops >= 400) await flush();
    }
    for (final m in rawMaterials) {
      put('rawMaterials', m.id, m.toMap()..['userId'] = uid);
      if (ops >= 400) await flush();
    }
    for (final b in productionBatches) {
      put('productionBatches', b.id, b.toMap()..['userId'] = uid);
      if (ops >= 400) await flush();
    }
    for (final d in dailyAvailability) {
      put('dailyAvailability', d.id, d.toMap()..['userId'] = uid);
      if (ops >= 400) await flush();
    }
    if (settings != null) {
      batch.set(_col(uid, 'settings').doc('config'),
          settings.toMap()..['userId'] = uid, SetOptions(merge: true));
      ops++;
    }
    await flush();
  }

  // -------------------------------------------------------------
  // Maintenance
  // -------------------------------------------------------------
  Future<void> _clearCollection(String name) async {
    final uid = requireUserId();
    final docs = await _col(uid, name).get();
    if (docs.docs.isEmpty) return;
    final batch = db.batch();
    for (final d in docs.docs) {
      batch.delete(d.reference);
    }
    await batch.commit();
  }

  @override
  Future<void> clearProducts() => _clearCollection('products');

  @override
  Future<void> clearClients() => _clearCollection('clients');

  @override
  Future<void> clearSales() => _clearCollection('sales');

  @override
  Future<void> resetSettings() => saveSettings(AppSettings());
}
