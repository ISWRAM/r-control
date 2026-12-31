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

/// Equivalente a IInventoryRepository. Los streams reemplazan los Flow.
abstract class InventoryRepository {
  Stream<List<Product>> observeProducts();
  Future<String> saveProduct(Product product);
  Future<void> updateStock(String productId, double newStock);
  Future<void> deleteProduct(String productId);

  Stream<List<Client>> observeClients();
  Future<String> saveClient(Client client);
  Future<void> deleteClient(String clientId);

  Stream<List<Supplier>> observeSuppliers();
  Future<String> saveSupplier(Supplier supplier);
  Future<void> deleteSupplier(String supplierId);

  Stream<List<PurchaseOrder>> observePurchaseOrders();
  Future<String> savePurchaseOrder(PurchaseOrder order);
  Future<void> updateOrderStatus(String orderId, String newStatus);
  Future<void> deletePurchaseOrder(String orderId);

  Stream<List<Sale>> observeSales();
  Future<String> recordSale(
      Sale sale, List<CartItem> cartItems,
      {List<DailyAvailability> daily = const []});
  Future<String> recordRefund(Sale refundSale, List<({Product product, double quantity})> returnedItems);

  Stream<List<Expense>> observeExpenses();
  Future<String> saveExpense(Expense expense);
  Future<void> deleteExpense(String expenseId);

  Stream<List<RawMaterial>> observeRawMaterials();
  Future<String> saveRawMaterial(RawMaterial material);
  Future<void> deleteRawMaterial(String materialId);

  /// Compra de materia prima: suma [quantity] al stock y recalcula
  /// unitCost = totalCost / quantity.
  Future<void> purchaseRawMaterial(
      RawMaterial material, double quantity, double totalCost);

  /// Producción por receta: descuenta los ingredientes de la materia prima
  /// y suma [units] al stock del producto.
  Future<void> produceBatch(
      Product product, List<RawMaterial> materials, double units);

  Stream<List<ProductionBatch>> observeProductionBatches();
  Future<void> addProductionBatch(ProductionBatch batch);

  /// Descarta [quantity] de un lote: reduce el stock del objetivo
  /// (material o producto) y el `remaining` del lote.
  Future<void> discardBatch(ProductionBatch batch, double quantity);

  /// Fabrica un preparado (materia prima con receta): valida ingredientes,
  /// descuenta su stock directo, suma al stock del material y crea lote con
  /// su caducidad.
  Future<void> produceMaterialBatch(
      RawMaterial material, List<RawMaterial> materials, double units);

  /// Disponibilidad diaria: por fecha y artículo (producto o materia prima
  /// vendible), [available] es lo marcado para venta y [remaining] baja con
  /// las ventas del día.
  Stream<List<DailyAvailability>> observeDailyAvailability();
  Future<void> saveDailyAvailability(DailyAvailability entry);
  Future<void> deleteDailyAvailability(String id);
  Future<void> consumeDailyAvailability(
      String targetType, String targetId, double quantity, String dateKey);

  Stream<AppSettings> observeSettings();
  Future<void> saveSettings(AppSettings settings);

  Future<void> clearProducts();
  Future<void> clearClients();
  Future<void> clearSales();
  Future<void> resetSettings();
}
