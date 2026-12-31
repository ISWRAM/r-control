import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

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

/// Port de LocalInventoryRepository.kt: persiste todo en un solo JSON
/// con el MISMO formato invenstock_local_data.json de la app Kotlin,
/// así los respaldos existentes se pueden importar directo.
class LocalInventoryRepository implements InventoryRepository {
  static const fileName = 'invenstock_local_data.json';
  final String localAccountName;
  final _uuid = const Uuid();

  late final File _file;
  bool _loaded = false;

  List<Product> _products = [];
  List<Client> _clients = [];
  List<Supplier> _suppliers = [];
  List<PurchaseOrder> _purchaseOrders = [];
  List<Sale> _sales = [];
  List<Expense> _expenses = [];
  List<RawMaterial> _rawMaterials = [];
  List<ProductionBatch> _productionBatches = [];
  List<DailyAvailability> _dailyAvailability = [];
  late AppSettings _settings;

  final _productsCtrl = StreamController<List<Product>>.broadcast();
  final _clientsCtrl = StreamController<List<Client>>.broadcast();
  final _suppliersCtrl = StreamController<List<Supplier>>.broadcast();
  final _ordersCtrl = StreamController<List<PurchaseOrder>>.broadcast();
  final _salesCtrl = StreamController<List<Sale>>.broadcast();
  final _expensesCtrl = StreamController<List<Expense>>.broadcast();
  final _settingsCtrl = StreamController<AppSettings>.broadcast();
  final _rawMaterialsCtrl = StreamController<List<RawMaterial>>.broadcast();
  final _batchesCtrl = StreamController<List<ProductionBatch>>.broadcast();
  final _dailyCtrl = StreamController<List<DailyAvailability>>.broadcast();

  LocalInventoryRepository({this.localAccountName = 'Comercio Local'}) {
    _settings = AppSettings(
      userId: 'local_account',
      businessName: localAccountName.isEmpty ? 'Mi Comercio Local' : localAccountName,
    );
  }

  Future<void> init() async {
    final dir = await getApplicationDocumentsDirectory();
    _file = File('${dir.path}/$fileName');
    _loadFromDisk();
    _emitAll();
  }

  void _emitAll() {
    _productsCtrl.add(List.unmodifiable(_products));
    _clientsCtrl.add(List.unmodifiable(_clients));
    _suppliersCtrl.add(List.unmodifiable(_suppliers));
    _ordersCtrl.add(List.unmodifiable(_purchaseOrders));
    _salesCtrl.add(List.unmodifiable(_sales));
    _expensesCtrl.add(List.unmodifiable(_expenses));
    _settingsCtrl.add(_settings);
    _rawMaterialsCtrl.add(List.unmodifiable(_rawMaterials));
    _batchesCtrl.add(List.unmodifiable(_productionBatches));
    _dailyCtrl.add(List.unmodifiable(_dailyAvailability));
  }

  Future<void> _loadFromDisk() async {
    _loaded = true;
    try {
      if (!await _file.exists()) {
        _seedInitialLocalData();
        await _persist();
        return;
      }
      final text = await _file.readAsString();
      if (text.trim().isEmpty) {
        _seedInitialLocalData();
        await _persist();
        return;
      }
      final root = jsonDecode(text) as Map<String, dynamic>;
      _products = _jsonList(root['products']).map(Product.fromLocalJson).toList();
      _clients = _jsonList(root['clients']).map(Client.fromLocalJson).toList();
      _suppliers = _jsonList(root['suppliers']).map(Supplier.fromLocalJson).toList();
      _purchaseOrders =
          _jsonList(root['purchaseOrders']).map(PurchaseOrder.fromLocalJson).toList();
      _sales = _jsonList(root['sales']).map(Sale.fromLocalJson).toList();
      _expenses = _jsonList(root['expenses']).map(Expense.fromLocalJson).toList();
      _rawMaterials = _jsonList(root['rawMaterials']).map(RawMaterial.fromLocalJson).toList();
      _productionBatches = _jsonList(root['productionBatches']).map(ProductionBatch.fromLocalJson).toList();
      _dailyAvailability = _jsonList(root['dailyAvailability']).map(DailyAvailability.fromLocalJson).toList();
      final s = root['settings'];
      if (s is Map<String, dynamic>) {
        _settings = AppSettings.fromLocalJson(s, localAccountName: localAccountName);
      }
    } catch (_) {
      _seedInitialLocalData();
      await _persist();
    }
  }

  List<Map<String, dynamic>> _jsonList(dynamic v) =>
      v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

  void _seedInitialLocalData() {
    _products = [
      const Product(id: 'loc_p1', userId: 'local', name: 'Refresco Cola 600ml', barcode: '7501055312345', category: 'Bebidas', costPrice: 12.0, salePrice: 18.0, currentStock: 30.0, minStock: 8.0, unit: 'pza'),
      const Product(id: 'loc_p2', userId: 'local', name: 'Agua Natural 1L', barcode: '7501000123456', category: 'Bebidas', costPrice: 7.0, salePrice: 12.0, currentStock: 5.0, minStock: 10.0, unit: 'pza'),
      const Product(id: 'loc_p3', userId: 'local', name: 'Papas Fritas 100g', barcode: '7509999000001', category: 'Snacks', costPrice: 14.0, salePrice: 22.0, currentStock: 20.0, minStock: 5.0, unit: 'pza'),
    ];
    _suppliers = [
      const Supplier(id: 'loc_s1', userId: 'local', name: 'Distribuidora San Juan', contactName: 'Esteban Morales', phone: '555-111-2233', email: 'pedidos@sanjuan.com', suppliedProductNames: 'Bebidas, Snacks'),
    ];
    _clients = [
      const Client(id: 'loc_c1', userId: 'local', name: 'Cliente Frecuente', taxId: 'XAXX010101000', phone: '555-444-5566'),
    ];
  }

  Future<void> _persist() async {
    if (!_loaded) return;
    try {
      final root = <String, dynamic>{
        'products': _products.map((p) => p.toLocalJson()).toList(),
        'clients': _clients.map((c) => c.toLocalJson()).toList(),
        'suppliers': _suppliers.map((s) => s.toLocalJson()).toList(),
        'purchaseOrders': _purchaseOrders.map((o) => o.toLocalJson()).toList(),
        'sales': _sales.map((s) => s.toLocalJson()).toList(),
        'expenses': _expenses.map((e) => e.toLocalJson()).toList(),
        'rawMaterials': _rawMaterials.map((m) => m.toLocalJson()).toList(),
        'productionBatches': _productionBatches.map((b) => b.toLocalJson()).toList(),
        'dailyAvailability': _dailyAvailability.map((d) => d.toLocalJson()).toList(),
        'settings': _settings.toLocalJson(),
      };
      await _file.writeAsString(const JsonEncoder.withIndent('  ').convert(root));
    } catch (_) {}
  }

  // -------------------------------------------------------------
  // Products
  // -------------------------------------------------------------
  @override
  Stream<List<Product>> observeProducts() async* {
    yield List.unmodifiable(_products);
    yield* _productsCtrl.stream;
  }

  @override
  Future<String> saveProduct(Product product) async {
    final id = product.id.isEmpty ? _uuid.v4() : product.id;
    final item = product.copyWith(id: id, userId: 'local_account');
    final idx = _products.indexWhere((p) => p.id == id);
    if (idx >= 0) {
      _products[idx] = item;
    } else {
      _products.add(item);
    }
    _emitAll();
    await _persist();
    return id;
  }

  @override
  Future<void> updateStock(String productId, double newStock) async {
    final idx = _products.indexWhere((p) => p.id == productId);
    if (idx >= 0) {
      _products[idx] = _products[idx].copyWith(currentStock: newStock);
      _emitAll();
      await _persist();
    }
  }

  @override
  Future<void> deleteProduct(String productId) async {
    _products.removeWhere((p) => p.id == productId);
    _emitAll();
    await _persist();
  }

  // -------------------------------------------------------------
  // Clients
  // -------------------------------------------------------------
  @override
  Stream<List<Client>> observeClients() async* {
    yield List.unmodifiable(_clients);
    yield* _clientsCtrl.stream;
  }

  @override
  Future<String> saveClient(Client client) async {
    final id = client.id.isEmpty ? _uuid.v4() : client.id;
    final item = client.copyWith(id: id, userId: 'local_account');
    final idx = _clients.indexWhere((c) => c.id == id);
    if (idx >= 0) {
      _clients[idx] = item;
    } else {
      _clients.add(item);
    }
    _emitAll();
    await _persist();
    return id;
  }

  @override
  Future<void> deleteClient(String clientId) async {
    _clients.removeWhere((c) => c.id == clientId);
    _emitAll();
    await _persist();
  }

  // -------------------------------------------------------------
  // Suppliers
  // -------------------------------------------------------------
  @override
  Stream<List<Supplier>> observeSuppliers() async* {
    yield List.unmodifiable(_suppliers);
    yield* _suppliersCtrl.stream;
  }

  @override
  Future<String> saveSupplier(Supplier supplier) async {
    final id = supplier.id.isEmpty ? _uuid.v4() : supplier.id;
    final item = supplier.copyWith(id: id, userId: 'local_account');
    final idx = _suppliers.indexWhere((s) => s.id == id);
    if (idx >= 0) {
      _suppliers[idx] = item;
    } else {
      _suppliers.add(item);
    }
    _emitAll();
    await _persist();
    return id;
  }

  @override
  Future<void> deleteSupplier(String supplierId) async {
    _suppliers.removeWhere((s) => s.id == supplierId);
    _emitAll();
    await _persist();
  }

  // -------------------------------------------------------------
  // Purchase Orders
  // -------------------------------------------------------------
  @override
  Stream<List<PurchaseOrder>> observePurchaseOrders() async* {
    yield List.unmodifiable(_purchaseOrders);
    yield* _ordersCtrl.stream;
  }

  @override
  Future<String> savePurchaseOrder(PurchaseOrder order) async {
    final id = order.id.isEmpty ? _uuid.v4() : order.id;
    final item = order.copyWith(id: id, userId: 'local_account');
    final idx = _purchaseOrders.indexWhere((o) => o.id == id);
    if (idx >= 0) {
      _purchaseOrders[idx] = item;
    } else {
      _purchaseOrders.add(item);
    }
    _emitAll();
    await _persist();
    return id;
  }

  @override
  Future<void> updateOrderStatus(String orderId, String newStatus) async {
    final idx = _purchaseOrders.indexWhere((o) => o.id == orderId);
    if (idx >= 0) {
      final o = _purchaseOrders[idx];
      _purchaseOrders[idx] = PurchaseOrder(
        id: o.id, userId: o.userId, supplierId: o.supplierId,
        supplierName: o.supplierName, orderNumber: o.orderNumber,
        itemsSummary: o.itemsSummary, totalAmount: o.totalAmount,
        status: newStatus, notes: o.notes, createdAt: o.createdAt,
      );
      _emitAll();
      await _persist();
    }
  }

  @override
  Future<void> deletePurchaseOrder(String orderId) async {
    _purchaseOrders.removeWhere((o) => o.id == orderId);
    _emitAll();
    await _persist();
  }

  // -------------------------------------------------------------
  // Sales
  // -------------------------------------------------------------
  @override
  Stream<List<Sale>> observeSales() async* {
    yield List.unmodifiable(_sales);
    yield* _salesCtrl.stream;
  }

  @override
  Future<String> recordSale(
      Sale sale, List<CartItem> cartItems,
      {List<DailyAvailability> daily = const []}) async {
    final id = _uuid.v4();
    _sales.add(sale.copyWith(id: id, userId: 'local_account'));
    final now = DateTime.now();
    final todayKey = todayDateKey(now);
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
        if (isMaterial) {
          final mIdx = _rawMaterials.indexWhere((m) => m.id == targetId);
          if (mIdx >= 0) {
            final newStock = _rawMaterials[mIdx].currentStock - item.quantity;
            _rawMaterials[mIdx] = _rawMaterials[mIdx]
                .copyWith(currentStock: newStock < 0 ? 0 : newStock);
          }
          continue;
        }
        final idx = _products.indexWhere((p) => p.id == item.product.id);
        if (idx >= 0) {
          final newStock = _products[idx].currentStock - item.quantity;
          _products[idx] = _products[idx].copyWith(currentStock: newStock < 0 ? 0 : newStock);
        }
      }
    }
    _emitAll();
    await _persist();
    return id;
  }

  @override
  Future<String> recordRefund(
    Sale refundSale,
    List<({Product product, double quantity})> returnedItems,
  ) async {
    final id = _uuid.v4();
    _sales.add(refundSale.copyWith(id: id, userId: 'local_account'));
    for (final item in returnedItems) {
      if (item.product.id.isNotEmpty) {
        final idx = _products.indexWhere((p) => p.id == item.product.id);
        if (idx >= 0) {
          _products[idx] = _products[idx]
              .copyWith(currentStock: _products[idx].currentStock + item.quantity);
        }
      }
    }
    _emitAll();
    await _persist();
    return id;
  }

  // -------------------------------------------------------------
  // Expenses
  // -------------------------------------------------------------
  @override
  Stream<List<Expense>> observeExpenses() async* {
    yield List.unmodifiable(_expenses);
    yield* _expensesCtrl.stream;
  }

  @override
  Future<String> saveExpense(Expense expense) async {
    final id = expense.id.isEmpty ? _uuid.v4() : expense.id;
    final item = expense.copyWith(id: id, userId: 'local_account');
    final idx = _expenses.indexWhere((e) => e.id == id);
    if (idx >= 0) {
      _expenses[idx] = item;
    } else {
      _expenses.add(item);
    }
    _emitAll();
    await _persist();
    return id;
  }

  @override
  Future<void> deleteExpense(String expenseId) async {
    _expenses.removeWhere((e) => e.id == expenseId);
    _emitAll();
    await _persist();
  }

  // -------------------------------------------------------------
  // Settings
  // -------------------------------------------------------------
  // -------------------------------------------------------------
  // Raw materials & recipes
  // -------------------------------------------------------------
  @override
  Stream<List<RawMaterial>> observeRawMaterials() async* {
    yield List.unmodifiable(_rawMaterials);
    yield* _rawMaterialsCtrl.stream;
  }

  @override
  Future<String> saveRawMaterial(RawMaterial material) async {
    final id = material.id.isEmpty ? _uuid.v4() : material.id;
    final item = material.copyWith(id: id);
    final idx = _rawMaterials.indexWhere((m) => m.id == id);
    if (idx >= 0) {
      _rawMaterials[idx] = item;
    } else {
      _rawMaterials.add(item);
    }
    _emitAll();
    await _persist();
    return id;
  }

  @override
  Future<void> deleteRawMaterial(String materialId) async {
    _rawMaterials.removeWhere((m) => m.id == materialId);
    _emitAll();
    await _persist();
  }

  @override
  Future<void> purchaseRawMaterial(
      RawMaterial material, double quantity, double totalCost) async {
    final idx = _rawMaterials.indexWhere((m) => m.id == material.id);
    if (idx < 0) return;
    final m = _rawMaterials[idx];
    _rawMaterials[idx] = m.copyWith(
      currentStock: m.currentStock + quantity,
      unitCost: quantity > 0 ? totalCost / quantity : m.unitCost,
    );
    _emitAll();
    await _persist();
  }

  @override
  Future<void> produceBatch(
      Product product, List<RawMaterial> materials, double units) async {
    for (final item in product.recipe) {
      final idx =
          _rawMaterials.indexWhere((m) => m.id == item.materialId);
      if (idx < 0) continue;
      final m = _rawMaterials[idx];
      _rawMaterials[idx] = m.copyWith(
          currentStock:
              (m.currentStock - item.quantity * units).clamp(0.0, double.infinity));
    }
    final pIdx = _products.indexWhere((p) => p.id == product.id);
    if (pIdx >= 0) {
      _products[pIdx] = _products[pIdx]
          .copyWith(currentStock: _products[pIdx].currentStock + units);
    }
    if (product.recipe.isNotEmpty) {
      _addBatchLocal(
        targetType: 'product',
        targetId: product.id,
        targetName: product.name,
        quantity: units,
        unit: product.unit,
        shelfLifeDays: product.shelfLifeDays,
      );
    }
    _emitAll();
    await _persist();
  }

  // -------------------------------------------------------------
  // Production batches
  // -------------------------------------------------------------
  void _addBatchLocal({
    required String targetType,
    required String targetId,
    required String targetName,
    required double quantity,
    required String unit,
    required int shelfLifeDays,
  }) {
    final now = DateTime.now();
    _productionBatches.add(ProductionBatch(
      id: _uuid.v4(),
      userId: 'local_account',
      targetType: targetType,
      targetId: targetId,
      targetName: targetName,
      quantity: quantity,
      remaining: quantity,
      unit: unit,
      producedAt: Timestamp.fromDate(now),
      expiresAt: shelfLifeDays > 0
          ? Timestamp.fromDate(now.add(Duration(days: shelfLifeDays)))
          : null,
    ));
  }

  @override
  Stream<List<ProductionBatch>> observeProductionBatches() async* {
    yield List.unmodifiable(_productionBatches);
    yield* _batchesCtrl.stream;
  }

  @override
  Future<void> addProductionBatch(ProductionBatch batch) async {
    _productionBatches.add(batch.copyWith(
        id: batch.id.isEmpty ? _uuid.v4() : batch.id,
        discardedAt: null));
    _emitAll();
    await _persist();
  }

  @override
  Future<void> discardBatch(ProductionBatch batch, double quantity) async {
    final idx = _productionBatches.indexWhere((b) => b.id == batch.id);
    if (idx < 0) return;
    final newRemaining =
        (batch.remaining - quantity).clamp(0.0, double.infinity);
    final fullyDiscarded = newRemaining <= 0;
    _productionBatches[idx] = batch.copyWith(
      remaining: newRemaining,
      discarded: fullyDiscarded,
      discardedAt:
          fullyDiscarded ? Timestamp.fromDate(DateTime.now()) : batch.discardedAt,
    );
    if (batch.targetType == 'material') {
      final mIdx = _rawMaterials.indexWhere((m) => m.id == batch.targetId);
      if (mIdx >= 0) {
        _rawMaterials[mIdx] = _rawMaterials[mIdx].copyWith(
            currentStock: (_rawMaterials[mIdx].currentStock - quantity)
                .clamp(0.0, double.infinity));
      }
    } else {
      final pIdx = _products.indexWhere((p) => p.id == batch.targetId);
      if (pIdx >= 0) {
        _products[pIdx] = _products[pIdx].copyWith(
            currentStock: (_products[pIdx].currentStock - quantity)
                .clamp(0.0, double.infinity));
      }
    }
    _emitAll();
    await _persist();
  }

  @override
  Future<void> produceMaterialBatch(
      RawMaterial material, List<RawMaterial> materials, double units) async {
    for (final item in material.recipe) {
      final idx =
          _rawMaterials.indexWhere((m) => m.id == item.materialId);
      if (idx < 0) continue;
      final m = _rawMaterials[idx];
      _rawMaterials[idx] = m.copyWith(
          currentStock:
              (m.currentStock - item.quantity * units).clamp(0.0, double.infinity));
    }
    final mIdx = _rawMaterials.indexWhere((m) => m.id == material.id);
    if (mIdx >= 0) {
      _rawMaterials[mIdx] = _rawMaterials[mIdx]
          .copyWith(currentStock: _rawMaterials[mIdx].currentStock + units);
    }
    _addBatchLocal(
      targetType: 'material',
      targetId: material.id,
      targetName: material.name,
      quantity: units,
      unit: material.unit,
      shelfLifeDays: material.shelfLifeDays,
    );
    _emitAll();
    await _persist();
  }

  // -------------------------------------------------------------
  // Daily availability
  // -------------------------------------------------------------
  @override
  Stream<List<DailyAvailability>> observeDailyAvailability() async* {
    yield List.unmodifiable(_dailyAvailability);
    yield* _dailyCtrl.stream;
  }

  @override
  Future<void> saveDailyAvailability(DailyAvailability entry) async {
    final id = entry.id.isEmpty
        ? DailyAvailability.buildId(
            entry.dateKey, entry.targetType, entry.targetId)
        : entry.id;
    final item = entry.copyWith(id: id, remaining: entry.available);
    final idx = _dailyAvailability.indexWhere((d) => d.id == id);
    if (idx >= 0) {
      _dailyAvailability[idx] = item;
    } else {
      _dailyAvailability.add(item);
    }
    _emitAll();
    await _persist();
  }

  @override
  Future<void> deleteDailyAvailability(String id) async {
    _dailyAvailability.removeWhere((d) => d.id == id);
    _emitAll();
    await _persist();
  }

  @override
  Future<void> consumeDailyAvailability(
      String targetType, String targetId, double quantity, String dateKey) async {
    final id = DailyAvailability.buildId(dateKey, targetType, targetId);
    final idx = _dailyAvailability.indexWhere((d) => d.id == id);
    if (idx < 0) return;
    final d = _dailyAvailability[idx];
    _dailyAvailability[idx] =
        d.copyWith(remaining: consumeRemaining(d.remaining, quantity));
    _emitAll();
    await _persist();
  }

  @override
  Stream<AppSettings> observeSettings() async* {
    yield _settings;
    yield* _settingsCtrl.stream;
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    _settings = settings.copyWith(userId: 'local_account');
    _emitAll();
    await _persist();
  }

  // -------------------------------------------------------------
  // Maintenance
  // -------------------------------------------------------------
  @override
  Future<void> clearProducts() async {
    _products = [];
    _emitAll();
    await _persist();
  }

  @override
  Future<void> clearClients() async {
    _clients = [];
    _emitAll();
    await _persist();
  }

  @override
  Future<void> clearSales() async {
    _sales = [];
    _emitAll();
    await _persist();
  }

  @override
  Future<void> resetSettings() async {
    _settings = AppSettings(
      userId: 'local_account',
      businessName: localAccountName.isEmpty ? 'Mi Comercio' : localAccountName,
    );
    _emitAll();
    await _persist();
  }

  // -------------------------------------------------------------
  // Respaldo (equivalente a exportBackupTo/importBackupFrom de Kotlin)
  // -------------------------------------------------------------
  /// JSON completo tal como va al disco — se comparte como archivo de respaldo.
  Future<String> exportBackupJson() => _file.readAsString();

  /// Ruta del archivo de datos local.
  String get backupFilePath => _file.path;

  /// Reemplaza todo el contenido local con un respaldo JSON válido.
  Future<void> importBackupJson(String jsonContent) async {
    await _file.writeAsString(jsonContent);
    _loaded = false;
    await _loadFromDisk();
    _emitAll();
  }

  Future<void> dispose() async {
    await Future.wait([
      _productsCtrl.close(), _clientsCtrl.close(), _suppliersCtrl.close(),
      _ordersCtrl.close(), _salesCtrl.close(), _expensesCtrl.close(),
      _settingsCtrl.close(),
    ]);
  }
}
