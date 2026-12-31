import '../data/inventory_repository.dart';
import '../models/client.dart';
import '../models/product.dart';
import '../models/purchase_order.dart';
import '../models/supplier.dart';

/// Port de MainViewModel.seedSampleData: carga un catálogo de muestra
/// (proveedores, productos, un cliente y una orden de compra) para probar
/// el POS sin capturar a mano. Funciona sobre cualquier repositorio.
Future<void> seedSampleData(InventoryRepository repo) async {
  final sId1 = await repo.saveSupplier(const Supplier(
    name: 'Distribuidora Bebidas del Centro',
    contactName: 'Roberto Méndez',
    phone: '555-234-5678',
    email: 'pedidos@bebidascentro.com',
    address: 'Calle Industria #45, Bodega 3',
    suppliedProductNames: 'Refrescos, Aguas, Jugos',
  ));

  final sId2 = await repo.saveSupplier(const Supplier(
    name: 'Abarrotes y Granos San Miguel',
    contactName: 'Laura Castillo',
    phone: '555-876-5432',
    email: 'ventas@sanmiguel.com',
    address: 'Central de Abastos Nave B',
    suppliedProductNames: 'Arroz, Azúcar, Aceite, Harinas',
  ));

  final sampleProducts = [
    Product(
        name: 'Refresco Cola 600ml',
        barcode: '7501055312345',
        category: 'Bebidas',
        costPrice: 12.0,
        salePrice: 18.0,
        currentStock: 45.0,
        minStock: 12.0,
        unit: 'pza',
        supplierId: sId1),
    Product(
        name: 'Agua Mineral 1L',
        barcode: '7501000123456',
        category: 'Bebidas',
        costPrice: 8.5,
        salePrice: 15.0,
        currentStock: 4.0, // low stock
        minStock: 10.0,
        unit: 'pza',
        supplierId: sId1),
    Product(
        name: 'Arroz Extra 1kg',
        barcode: '7509999000001',
        category: 'Abarrotes',
        costPrice: 22.0,
        salePrice: 32.0,
        currentStock: 28.0,
        minStock: 8.0,
        unit: 'kg',
        supplierId: sId2),
    Product(
        name: 'Aceite Vegetal 900ml',
        barcode: '7509999000002',
        category: 'Abarrotes',
        costPrice: 35.0,
        salePrice: 48.0,
        currentStock: 3.0, // low stock
        minStock: 6.0,
        unit: 'pza',
        supplierId: sId2),
    const Product(
        name: 'Galletas de Chocolate 150g',
        barcode: '7509999000003',
        category: 'Snacks',
        costPrice: 10.0,
        salePrice: 16.5,
        currentStock: 30.0,
        minStock: 10.0,
        unit: 'pza'),
  ];
  for (final p in sampleProducts) {
    await repo.saveProduct(p);
  }

  await repo.saveClient(const Client(
    name: 'Restaurante La Cabaña',
    taxId: 'CAB120304XYZ',
    phone: '555-901-2345',
    email: 'facturas@lacabana.com',
    address: 'Av. Reforma 200, Col. Centro',
  ));

  if (sId1.isNotEmpty) {
    await repo.savePurchaseOrder(PurchaseOrder(
      supplierId: sId1,
      supplierName: 'Distribuidora Bebidas del Centro',
      orderNumber: 'OC-8821',
      itemsSummary: '60x Refrescos Cola 600ml\n30x Agua Mineral 1L',
      totalAmount: 975.0,
      status: 'PENDIENTE',
      notes: 'Entrega programada para viernes por la mañana',
    ));
  }
}
