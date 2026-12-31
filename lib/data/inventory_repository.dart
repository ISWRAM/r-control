import '../models/app_settings.dart';
import '../models/client.dart';
import '../models/expense.dart';
import '../models/product.dart';
import '../models/purchase_order.dart';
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
  Future<String> recordSale(Sale sale, List<CartItem> cartItems);
  Future<String> recordRefund(Sale refundSale, List<({Product product, double quantity})> returnedItems);

  Stream<List<Expense>> observeExpenses();
  Future<String> saveExpense(Expense expense);
  Future<void> deleteExpense(String expenseId);

  Stream<AppSettings> observeSettings();
  Future<void> saveSettings(AppSettings settings);

  Future<void> clearProducts();
  Future<void> clearClients();
  Future<void> clearSales();
  Future<void> resetSettings();
}
