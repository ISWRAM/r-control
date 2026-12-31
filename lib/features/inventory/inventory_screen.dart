import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/product.dart';
import '../../models/raw_material.dart';
import '../../providers/providers.dart';
import '../../util/app_sheet.dart';
import '../../util/csv_export.dart';
import '../../util/production_utils.dart';
import '../../util/recipe_utils.dart';
import '../batches/batches_sheet.dart';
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
      final register = await showAppSheet<bool>(
        context: context,
        title: 'Código no registrado',
        builder: (ctx) => Text('El código $code no existe en el inventario. '
            '¿Registrar un producto nuevo?'),
        actionsBuilder: (ctx) => [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Registrar')),
        ],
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
    final shelfDaysCtrl =
        TextEditingController(text: '${existing?.shelfLifeDays ?? 0}');
    final suppliers = ref.read(suppliersProvider).value ?? const [];
    String? supplierId = existing?.supplierId.isNotEmpty == true ? existing!.supplierId : null;
    // Receta: ingredientes de materia prima por unidad de producto.
    final recipeEdits = <({String? materialId, TextEditingController qtyCtrl})>[
      for (final item in existing?.recipe ?? const <RecipeItem>[])
        (
          materialId: item.materialId,
          qtyCtrl: TextEditingController(
              text: item.quantity == item.quantity.roundToDouble()
                  ? item.quantity.toInt().toString()
                  : item.quantity.toString())
        ),
    ];
    var usesRecipe = (existing?.recipe.isNotEmpty ?? false) && !isService;
    var madeToOrder = existing?.madeToOrder ?? false;

    List<RecipeItem> draftRecipe() => [
          for (final e in recipeEdits)
            if (e.materialId != null && (double.tryParse(e.qtyCtrl.text) ?? 0) > 0)
              RecipeItem(
                  materialId: e.materialId!,
                  quantity: double.parse(e.qtyCtrl.text)),
        ];

    final saved = await showAppSheet<bool>(
      context: context,
      title: duplicate
          ? 'Duplicar producto'
          : existing == null
              ? (isService ? 'Nuevo servicio' : 'Nuevo producto')
              : (isService ? 'Editar servicio' : 'Editar producto'),
      actionsBuilder: (ctx) => [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
      ],
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          // Materia prima en vivo: la sección de receta aparece aunque el
          // stream no hubiera emitido al abrir el editor.
          final materials =
              ref.watch(rawMaterialsProvider).value ?? const <RawMaterial>[];
          return StatefulBuilder(
        builder: (ctx, setState) => Column(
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
                          readOnly: usesRecipe && recipeEdits.isNotEmpty,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                              labelText: usesRecipe && recipeEdits.isNotEmpty
                                  ? 'Costo (calculado por receta)'
                                  : 'Costo')),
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
                if (!isService)
                  SwitchListTile(
                    key: const Key('uses_recipe_switch'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Elaborado con materia prima'),
                    subtitle: const Text(
                        'Permite armar una receta y calcular el costo automáticamente',
                        style: TextStyle(fontSize: 11)),
                    value: usesRecipe,
                    onChanged: (v) => setState(() {
                      usesRecipe = v;
                      if (!v) {
                        madeToOrder = false;
                        recipeEdits.clear();
                      }
                    }),
                  ),
                if (!isService) ...[
                  if (!madeToOrder)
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
                    )
                  else ...[
                    TextField(
                        controller: unitCtrl,
                        decoration: const InputDecoration(labelText: 'Unidad')),
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                          'Para preparación: no requiere stock inicial; '
                          'se produce en lotes desde Inventario.',
                          style: TextStyle(fontSize: 11)),
                    ),
                  ],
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
                  const SizedBox(height: 12),
                  // --- Receta de materia prima (solo si usa receta) ---
                  if (usesRecipe) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Receta (materia prima por unidad)',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Theme.of(ctx).colorScheme.primary)),
                    ),
                    if (materials.isEmpty)
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                            'Registra materia prima en Más → Materia Prima para armar recetas.',
                            style: TextStyle(fontSize: 11)),
                      ),
                    for (var i = 0; i < recipeEdits.length; i++)
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<String>(
                              initialValue: recipeEdits[i].materialId,
                              isExpanded: true,
                              decoration:
                                  const InputDecoration(labelText: 'Ingrediente'),
                              items: materials
                                  .map((m) => DropdownMenuItem(
                                      value: m.id,
                                      child: Text('${m.name} (${m.unit})',
                                          overflow: TextOverflow.ellipsis)))
                                  .toList(),
                              onChanged: (v) => setState(() =>
                                  recipeEdits[i] = (
                                    materialId: v,
                                    qtyCtrl: recipeEdits[i].qtyCtrl
                                  )),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: recipeEdits[i].qtyCtrl,
                              keyboardType: TextInputType.number,
                              decoration:
                                  const InputDecoration(labelText: 'Cant.'),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline,
                                size: 20),
                            onPressed: () =>
                                setState(() => recipeEdits.removeAt(i)),
                          ),
                        ],
                      ),
                    if (materials.isNotEmpty)
                      TextButton.icon(
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Agregar ingrediente'),
                        onPressed: () => setState(() => recipeEdits.add(
                            (materialId: null,
                                qtyCtrl: TextEditingController(text: '1')))),
                      ),
                    if (draftRecipe().isNotEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Costo receta por unidad: ${recipeCost(draftRecipe(), materials).toStringAsFixed(2)} (se usará como costo del producto)',
                          style: const TextStyle(
                              fontSize: 11, fontStyle: FontStyle.italic),
                        ),
                      ),
                    // Alertas: no se puede preparar con la materia prima actual.
                    for (final issue
                        in recipeIssues(draftRecipe(), materials, units: 1))
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text('• ${issue.message}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.red,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                    if (usesRecipe && draftRecipe().isEmpty)
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Text(
                              '• Agrega al menos un ingrediente para guardar la receta',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.red,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                    SwitchListTile(
                      key: const Key('made_to_order_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Para preparación / fabricación'),
                      subtitle: const Text(
                          'Stock opcional; se fabrica bajo demanda con la receta',
                          style: TextStyle(fontSize: 11)),
                      value: madeToOrder,
                      onChanged: (v) => setState(() => madeToOrder = v),
                    ),
                    TextField(
                      controller: shelfDaysCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Días de caducidad (0 = no caduca)'),
                    ),
                  ],
                ] else ...[
                  TextField(controller: durationCtrl, decoration: const InputDecoration(labelText: 'Duración estimada (ej. 1.5 hrs)')),
                  TextField(controller: warrantyCtrl, decoration: const InputDecoration(labelText: 'Garantía')),
                ],
              ],
        ),
          );
        },
      ),
    );

    if (saved != true || !mounted) return;
    final recipe = usesRecipe ? draftRecipe() : const <RecipeItem>[];
    if (usesRecipe && recipe.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Agrega al menos un ingrediente a la receta')));
      return;
    }
    final made = isService ? false : (usesRecipe && madeToOrder);
    final repo = await ref.read(repositoryProvider.future);
    final latestMaterials =
        ref.read(rawMaterialsProvider).value ?? const <RawMaterial>[];
    try {
      await repo.saveProduct(Product(
        id: duplicate ? '' : (existing?.id ?? ''),
        userId: existing?.userId ?? '',
        name: nameCtrl.text.trim(),
        barcode: isService ? '' : barcodeCtrl.text.trim(),
        category: categoryCtrl.text.trim().isEmpty
            ? (isService ? 'Mecánica General' : 'General')
            : categoryCtrl.text.trim(),
        costPrice: recipe.isNotEmpty
            ? recipeCost(recipe, latestMaterials)
            : (double.tryParse(costCtrl.text) ?? 0),
        recipe: isService ? const [] : recipe,
        madeToOrder: made,
        shelfLifeDays: usesRecipe
            ? (int.tryParse(shelfDaysCtrl.text) ?? 0).clamp(0, 3650)
            : 0,
        salePrice: double.tryParse(priceCtrl.text) ?? 0,
        currentStock: isService
            ? 0
            : (made
                ? (existing?.currentStock ?? 0)
                : (double.tryParse(stockCtrl.text) ?? 0)),
        minStock: isService ? 0 : (made ? 0 : (double.tryParse(minStockCtrl.text) ?? 5)),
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
    final batches = ref.watch(productionBatchesProvider).value ?? const [];
    final now = DateTime.now();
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
                            subtitle: Builder(builder: (_) {
                              final legend =
                                  activeExpiryLegend(batches, p.id, now);
                              final base = p.isService
                                  ? [p.category, p.estimatedDuration]
                                      .where((s) => s.isNotEmpty)
                                      .join(' • ')
                                  : 'Stock ${_fmt(p.currentStock)} ${p.unit} • mín ${_fmt(p.minStock)}';
                              return Text(
                                legend != null ? '$base • ${legend.label}' : base,
                                style: legend != null
                                    ? TextStyle(
                                        color: legend.color,
                                        fontWeight: FontWeight.w600)
                                    : null,
                              );
                            }),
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
                                PopupMenuButton<String>(
                                  tooltip: 'Acciones',
                                  icon: const Icon(Icons.more_vert, size: 20),
                                  onSelected: (v) {
                                    if (v == 'duplicate') {
                                      _editProduct(p, null, true);
                                    } else if (v == 'delete') {
                                      _confirmDelete(p);
                                    } else if (v == 'produce') {
                                      _produceBatch(p);
                                    } else if (v == 'batches') {
                                      showBatchesSheet(context, ref,
                                          targetType: 'product',
                                          targetId: p.id,
                                          title: 'Lotes: ${p.name}');
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    if (p.recipe.isNotEmpty)
                                      const PopupMenuItem(
                                          value: 'produce',
                                          child: Text('Producir lote')),
                                    if (p.recipe.isNotEmpty)
                                      const PopupMenuItem(
                                          value: 'batches',
                                          child: Text('Lotes y caducidad')),
                                    const PopupMenuItem(
                                        value: 'duplicate',
                                        child: Text('Duplicar')),
                                    const PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Eliminar')),
                                  ],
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

  /// Producción por receta: valida que haya materia prima suficiente,
  /// descuenta los ingredientes y suma el lote al stock del producto.
  Future<void> _produceBatch(Product p) async {
    final materials = ref.read(rawMaterialsProvider).value ?? const <RawMaterial>[];
    final batches =
        ref.read(productionBatchesProvider).value ?? const [];
    final unitsCtrl = TextEditingController(text: '1');

    final saved = await showAppSheet<bool>(
      context: context,
      title: 'Producir lote: ${p.name}',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final units = double.tryParse(unitsCtrl.text) ?? 0;
          final issues = recipeIssues(p.recipe, materials, units: units);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: unitsCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                    labelText: 'Unidades a producir (${p.unit})'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              const Text('Ingredientes necesarios:',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              for (final item in p.recipe)
                Builder(builder: (_) {
                  final m = materials
                      .where((x) => x.id == item.materialId)
                      .firstOrNull;
                  final needed = item.quantity * units;
                  final missing = m == null || needed > m.currentStock;
                  return Text(
                    '• ${m?.name ?? 'Ingrediente eliminado'}: ${needed.toStringAsFixed(2)} ${m?.unit ?? ''} '
                    '(hay ${m?.currentStock.toStringAsFixed(2) ?? '0'})',
                    style: TextStyle(
                        fontSize: 12,
                        color: missing ? Colors.red : Colors.green.shade800),
                  );
                }),
              if (issues.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'No se puede preparar:\n${issues.map((e) => '• ${e.message}').join('\n')}',
                    style: const TextStyle(
                        color: Colors.red, fontWeight: FontWeight.bold),
                  ),
                ),
              // Advertencia de ingredientes por vencer/vencidos.
              for (final item in p.recipe)
                Builder(builder: (_) {
                  final legend = activeExpiryLegend(batches, item.materialId, DateTime.now());
                  if (legend == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '⚠ ${legend.label} de un ingrediente',
                      style: TextStyle(
                          fontSize: 11,
                          color: legend.color,
                          fontWeight: FontWeight.w600),
                    ),
                  );
                }),
              if (p.shelfLifeDays > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Este producto caduca en ${p.shelfLifeDays} días.',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                'Al confirmar se descuenta la materia prima y se suman $units ${p.unit} al stock.',
                style: const TextStyle(fontSize: 11),
              ),
            ],
          );
        },
      ),
      actionsBuilder: (ctx) => [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Producir')),
      ],
    );

    if (saved != true || !mounted) return;
    final units = double.tryParse(unitsCtrl.text) ?? 0;
    if (units <= 0) return;
    // Validación final contra el stock actual.
    final issues = recipeIssues(p.recipe, materials, units: units);
    if (issues.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('No se puede preparar: ${issues.first.message}')));
      return;
    }
    final repo = await ref.read(repositoryProvider.future);
    try {
      await repo.produceBatch(p, materials, units);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Lote producido: +$units ${p.unit} de ${p.name}')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error al producir: $e')));
      }
    }
  }

  Future<void> _confirmDelete(Product p) async {
    final ok = await showAppSheet<bool>(
      context: context,
      title: 'Eliminar',
      builder: (ctx) => Text("¿Eliminar '${p.name}'?"),
      actionsBuilder: (ctx) => [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar')),
      ],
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
