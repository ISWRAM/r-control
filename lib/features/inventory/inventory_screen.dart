import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/product.dart';
import '../../providers/providers.dart';
import '../../util/csv_export.dart';
import '../pos/barcode_scanner_screen.dart';
import '../pos/pos_screen.dart' show prefilledBarcodeProvider;

/// Inventario con pestañas Productos / Servicios — equivalente a
/// InventoryScreen + ServicesScreen del Kotlin. Los servicios son
/// Product con isService = true (sin stock, con duración y garantía).
class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 2, vsync: this);
  String _search = '';
  String _category = 'Todos';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _tab.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Escáner desde el buscador: si el código existe, filtra la lista;
  /// si no, ofrece registrar el producto nuevo con ese código.
  Future<void> _scanSearch() async {
    final code = await Navigator.of(context).push<String>(
        MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()));
    if (code == null || !mounted) return;
    final all = ref.read(productsProvider).value ?? const <Product>[];
    final match =
        all.where((p) => p.barcode.trim() == code.trim()).firstOrNull;
    if (match != null) {
      setState(() {
        _search = code;
        _searchCtrl.text = code;
      });
    } else {
      final register = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Código no registrado'),
          content: Text('El código $code no existe en el inventario. '
              '¿Registrar un producto nuevo?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Registrar')),
          ],
        ),
      );
      if (register == true && mounted) {
        // Si el código no existe y hay búsqueda activa, limpia para que el
        // producto recién creado sea visible al guardar.
        setState(() {
          _search = '';
          _searchCtrl.clear();
        });
        await _editProduct(null, code);
      }
    }
  }

  Future<void> _editProduct(
      [Product? existing, String? prefilledBarcode, bool duplicate = false]) async {
    final isService = existing?.isService ?? (_tab.index == 1);
    final existingCategories = (ref.read(productsProvider).value ??
            const <Product>[])
        .map((p) => p.category)
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final barcodeCtrl =
        TextEditingController(text: prefilledBarcode ?? existing?.barcode ?? '');
    final categoryCtrl = TextEditingController(
        text: existing?.category ?? (isService ? 'Mecánica General' : 'General'));
    final unitCtrl = TextEditingController(text: existing?.unit ?? 'pza');
    final costCtrl = TextEditingController(
        text: existing != null ? existing.costPrice.toStringAsFixed(2) : '');
    final priceCtrl = TextEditingController(
        text: existing != null ? existing.salePrice.toStringAsFixed(2) : '');
    final stockCtrl = TextEditingController(
        text: existing != null ? existing.currentStock.toStringAsFixed(0) : '');
    final minStockCtrl = TextEditingController(
        text: existing?.minStock.toStringAsFixed(0) ?? '5');
    final durationCtrl = TextEditingController(text: existing?.estimatedDuration ?? '');
    final warrantyCtrl = TextEditingController(text: existing?.warrantyText ?? '');
    final suppliers = ref.read(suppliersProvider).value ?? const [];
    String? supplierId = existing?.supplierId.isNotEmpty == true ? existing!.supplierId : null;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(duplicate
              ? 'Duplicar producto'
              : existing == null
                  ? (isService ? 'Nuevo servicio' : 'Nuevo producto')
                  : (isService ? 'Editar servicio' : 'Editar producto')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre')),
                // Categoría: autocompletado con las ya registradas,
                // o se escribe una nueva directamente.
                Autocomplete<String>(
                  initialValue: TextEditingValue(text: categoryCtrl.text),
                  optionsBuilder: (value) {
                    final q = value.text.toLowerCase();
                    return q.isEmpty
                        ? existingCategories
                        : existingCategories
                            .where((c) => c.toLowerCase().contains(q));
                  },
                  onSelected: (v) => categoryCtrl.text = v,
                  fieldViewBuilder:
                      (ctx, fieldCtrl, focusNode, onFieldSubmitted) =>
                          TextField(
                    controller: fieldCtrl,
                    focusNode: focusNode,
                    decoration: const InputDecoration(
                      labelText: 'Categoría',
                      hintText: 'Elige una existente o escribe nueva',
                      suffixIcon: Icon(Icons.arrow_drop_down),
                    ),
                    onChanged: (v) => categoryCtrl.text = v,
                  ),
                ),
                if (!isService)
                  TextField(controller: barcodeCtrl, decoration: const InputDecoration(labelText: 'Código de barras')),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                          controller: costCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Costo')),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                          controller: priceCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Precio venta')),
                    ),
                  ],
                ),
                if (!isService) ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                            controller: stockCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Stock')),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                            controller: minStockCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Stock mín.')),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                            controller: unitCtrl,
                            decoration: const InputDecoration(labelText: 'Unidad')),
                      ),
                    ],
                  ),
                  if (suppliers.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue: supplierId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Proveedor'),
                      items: suppliers
                          .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                          .toList(),
                      onChanged: (v) => setState(() => supplierId = v),
                    ),
                ] else ...[
                  TextField(controller: durationCtrl, decoration: const InputDecoration(labelText: 'Duración estimada (ej. 1.5 hrs)')),
                  TextField(controller: warrantyCtrl, decoration: const InputDecoration(labelText: 'Garantía')),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
          ],
        ),
      ),
    );

    if (saved != true || !mounted) return;
    final repo = await ref.read(repositoryProvider.future);
    try {
      await repo.saveProduct(Product(
        id: duplicate ? '' : (existing?.id ?? ''),
        userId: existing?.userId ?? '',
        name: nameCtrl.text.trim(),
        barcode: isService ? '' : barcodeCtrl.text.trim(),
        category: categoryCtrl.text.trim().isEmpty
            ? (isService ? 'Mecánica General' : 'General')
            : categoryCtrl.text.trim(),
        costPrice: double.tryParse(costCtrl.text) ?? 0,
        salePrice: double.tryParse(priceCtrl.text) ?? 0,
        currentStock: isService ? 0 : (double.tryParse(stockCtrl.text) ?? 0),
        minStock: isService ? 0 : (double.tryParse(minStockCtrl.text) ?? 5),
        unit: isService ? 'servicio' : unitCtrl.text.trim().ifEmpty('pza'),
        supplierId: isService ? '' : (supplierId ?? ''),
        isService: isService,
        estimatedDuration: isService ? durationCtrl.text.trim() : '',
        warrantyText: isService ? warrantyCtrl.text.trim() : '',
        createdAt: duplicate ? null : existing?.createdAt,
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error al guardar: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Código escaneado sin producto: el POS lo prellena aquí para abrir
    // el editor de producto directamente. ref.listen (no watch + set en
    // build): mutar un provider durante el build lanza excepción.
    ref.listen<String?>(prefilledBarcodeProvider, (prev, next) {
      if (next == null) return;
      ref.read(prefilledBarcodeProvider.notifier).set(null);
      _editProduct(null, next);
    });

    final productsAsync = ref.watch(productsProvider);
    final cur = ref.watch(settingsProvider).value?.currencySymbol ?? r'$';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventario'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              final all = productsAsync.value ?? const <Product>[];
              if (v == 'products') {
                CsvExport.share('productos.csv',
                    CsvExport.productsToCsv(all.where((p) => !p.isService).toList()));
              } else if (v == 'services') {
                CsvExport.share('servicios.csv',
                    CsvExport.servicesToCsv(all.where((p) => p.isService).toList()));
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'products', child: Text('Exportar productos CSV')),
              PopupMenuItem(value: 'services', child: Text('Exportar servicios CSV')),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tab,
          onTap: (_) => setState(() {}),
          tabs: const [Tab(text: 'Productos'), Tab(text: 'Servicios')],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add_product_fab'),
        onPressed: () => _editProduct(),
        child: const Icon(Icons.add),
      ),
      body: productsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (all) {
          final isServiceTab = _tab.index == 1;
          var list = all.where((p) => p.isService == isServiceTab).toList();
          final categories = ['Todos', ...list.map((p) => p.category).toSet()];
          if (_category != 'Todos') {
            list = list.where((p) => p.category == _category).toList();
          }
          if (_search.isNotEmpty) {
            final q = _search.toLowerCase();
            list = list.where((p) =>
                p.name.toLowerCase().contains(q) ||
                p.barcode.toLowerCase().contains(q)).toList();
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Buscar por nombre o código',
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      key: const Key('inventory_scan_button'),
                      tooltip: 'Escanear código',
                      icon: const Icon(Icons.qr_code_scanner),
                      onPressed: _scanSearch,
                    ),
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: [
                    for (final c in categories)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                        child: FilterChip(
                          label: Text(c),
                          selected: _category == c,
                          onSelected: (_) =>
                              setState(() => _category = _category == c ? 'Todos' : c),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: list.isEmpty
                    ? Center(
                        child: Text(isServiceTab
                            ? 'Sin servicios registrados'
                            : 'Sin productos registrados'))
                    : ListView.builder(
                        itemCount: list.length,
                        itemBuilder: (ctx, i) {
                          final p = list[i];
                          return ListTile(
                            leading: Icon(p.isService ? Icons.build : Icons.inventory_2,
                                color: p.isLowStock ? Colors.red : null),
                            title: Text(p.name),
                            subtitle: Text(p.isService
                                ? [p.category, p.estimatedDuration]
                                    .where((s) => s.isNotEmpty)
                                    .join(' • ')
                                : 'Stock ${_fmt(p.currentStock)} ${p.unit} • mín ${_fmt(p.minStock)}'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('$cur${p.salePrice.toStringAsFixed(2)}',
                                    style: const TextStyle(fontWeight: FontWeight.bold)),
                                if (p.isLowStock)
                                  const Padding(
                                    padding: EdgeInsets.only(left: 6),
                                    child: Icon(Icons.warning_amber,
                                        color: Colors.red, size: 18),
                                  ),
                                IconButton(
                                  tooltip: 'Duplicar',
                                  icon: const Icon(Icons.copy, size: 20),
                                  onPressed: () =>
                                      _editProduct(p, null, true),
                                ),
                                IconButton(
                                  tooltip: 'Eliminar',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _confirmDelete(p),
                                ),
                              ],
                            ),
                            onTap: () => _editProduct(p),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(Product p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar'),
        content: Text("¿Eliminar '${p.name}'?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok == true) {
      final repo = await ref.read(repositoryProvider.future);
      await repo.deleteProduct(p.id);
    }
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
