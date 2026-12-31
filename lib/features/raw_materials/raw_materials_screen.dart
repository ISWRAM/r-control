import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/raw_material.dart';
import '../../providers/providers.dart';
import '../../util/app_sheet.dart';
import '../../util/production_utils.dart';
import '../../util/recipe_utils.dart';
import '../batches/batches_sheet.dart';
import '../pos/barcode_scanner_screen.dart';

/// Materia prima para recetas: stock por unidad base (pza/g/ml), costo por
/// unidad calculado en cada compra, preparados con receta propia y lotes
/// con caducidad (perecederos).
class RawMaterialsScreen extends ConsumerWidget {
  const RawMaterialsScreen({super.key});

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

  /// Escáner desde la barra superior: si el código ya está registrado abre
  /// el material existente; si no, abre el alta con el código prellenado.
  Future<void> _scanToRegister(BuildContext context, WidgetRef ref) async {
    final code = await Navigator.of(context).push<String>(
        MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()));
    if (code == null || !context.mounted) return;
    final materials =
        ref.read(rawMaterialsProvider).value ?? const <RawMaterial>[];
    final match = materials
        .where((m) => m.barcode.trim() == code.trim())
        .firstOrNull;
    if (match != null) {
      await _editMaterial(context, ref, match);
    } else {
      await _editMaterial(context, ref, null, code.trim());
    }
  }

  Future<void> _editMaterial(BuildContext context, WidgetRef ref,
      [RawMaterial? existing, String? prefilledBarcode]) async {
    final materials = ref.read(rawMaterialsProvider).value ?? const <RawMaterial>[];
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final supplierCtrl =
        TextEditingController(text: existing?.supplierName ?? '');
    final barcodeCtrl =
        TextEditingController(text: prefilledBarcode ?? existing?.barcode ?? '');
    final salePriceCtrl = TextEditingController(
        text: existing != null && existing.salePrice > 0
            ? existing.salePrice.toStringAsFixed(2)
            : '');
    final qtyCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final shelfDaysCtrl =
        TextEditingController(text: '${existing?.shelfLifeDays ?? 0}');
    final cur = ref.read(settingsProvider).value?.currencySymbol ?? r'$';
    String unit = existing?.unit ?? 'g';
    var forSale = existing?.availableForSale ?? false;
    var usesRecipe = existing?.isPrepared ?? false;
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

    List<RecipeItem> draftRecipe() => [
          for (final e in recipeEdits)
            if (e.materialId != null && (double.tryParse(e.qtyCtrl.text) ?? 0) > 0)
              RecipeItem(
                  materialId: e.materialId!,
                  quantity: double.parse(e.qtyCtrl.text)),
        ];

    final saved = await showAppSheet<bool>(
      context: context,
      title: existing == null ? 'Nueva materia prima' : 'Editar materia prima',
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final liveMaterials =
              ref.watch(rawMaterialsProvider).value ?? const <RawMaterial>[];
          return StatefulBuilder(
            builder: (ctx, setState) {
              final initialQty = double.tryParse(qtyCtrl.text) ?? 0;
              final initialCost = double.tryParse(costCtrl.text) ?? 0;
              final initialUnitCost = initialQty > 0
                  ? initialCost / initialQty
                  : (existing?.unitCost ?? 0);
              final draft = draftRecipe();
              final preparedCost = recipeCost(draft, liveMaterials);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Nombre (ej. Camarón, Limón, Chile)')),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: unit,
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'Unidad base (stock y recetas)'),
                    items: const [
                      DropdownMenuItem(value: 'pza', child: Text('Piezas (pza)')),
                      DropdownMenuItem(value: 'g', child: Text('Gramos (g)')),
                      DropdownMenuItem(value: 'ml', child: Text('Mililitros (ml)')),
                    ],
                    onChanged: (v) => setState(() => unit = v ?? 'g'),
                  ),
                  TextField(
                      controller: supplierCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Proveedor (opcional)')),
                  const SizedBox(height: 8),
                  TextField(
                    controller: barcodeCtrl,
                    decoration: InputDecoration(
                      labelText: 'Código de barras / QR (opcional)',
                      suffixIcon: IconButton(
                        key: const Key('material_scan_button'),
                        tooltip: 'Escanear',
                        icon: const Icon(Icons.qr_code_scanner),
                        onPressed: () async {
                          final code = await Navigator.of(ctx).push<String>(
                              MaterialPageRoute(
                                  builder: (_) => const BarcodeScannerScreen()));
                          if (code != null && ctx.mounted) {
                            setState(() => barcodeCtrl.text = code.trim());
                          }
                        },
                      ),
                    ),
                  ),
                  const Divider(height: 20),
                  SwitchListTile(
                    key: const Key('prepared_switch'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Preparado (elaborado con otras materias primas)'),
                    subtitle: const Text(
                        'Combina materias primas, se fabrica y puede tener caducidad',
                        style: TextStyle(fontSize: 11)),
                    value: usesRecipe,
                    onChanged: (v) => setState(() {
                      usesRecipe = v;
                      if (!v) recipeEdits.clear();
                    }),
                  ),
                  if (usesRecipe) ...[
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
                              items: liveMaterials
                                  .where((m) => m.id != (existing?.id ?? ''))
                                  .map((m) => DropdownMenuItem(
                                      value: m.id,
                                      child: Text(
                                          '${m.name}${m.isPrepared ? ' (preparado)' : ''} (${m.unit})',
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
                    TextButton.icon(
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Agregar ingrediente'),
                      onPressed: () => setState(() => recipeEdits.add(
                          (materialId: null,
                              qtyCtrl: TextEditingController(text: '1')))),
                    ),
                    TextField(
                      controller: shelfDaysCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Días de caducidad (0 = no caduca)'),
                    ),
                    if (draft.isNotEmpty)
                      Text(
                        'Costo por $unit: $cur${preparedCost.toStringAsFixed(4)} (calculado por receta)',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    for (final issue in recipeIssues(draft, liveMaterials))
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text('• ${issue.message}',
                            style: const TextStyle(
                                fontSize: 11,
                                color: Colors.red,
                                fontWeight: FontWeight.w600)),
                      ),
                  ] else if (existing == null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Primera compra (opcional)',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(ctx).colorScheme.primary),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                              controller: qtyCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                  labelText: 'Cantidad ($unit)',
                                  hintText: unit == 'g'
                                      ? 'Ej. 1000 para 1 kg'
                                      : unit == 'ml'
                                          ? 'Ej. 1000 para 1 L'
                                          : 'Ej. 50 piezas'),
                              onChanged: (_) => setState(() {})),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                              controller: costCtrl,
                              keyboardType: TextInputType.number,
                              decoration:
                                  InputDecoration(labelText: 'Costo total ($cur)'),
                              onChanged: (_) => setState(() {})),
                        ),
                      ],
                    ),
                    if (initialUnitCost > 0)
                      Text(
                        'Costo por $unit: $cur${initialUnitCost.toStringAsFixed(4)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                  ],
                  const Divider(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Disponible para venta en el menú'),
                    subtitle: Text(
                        'Aparece como artículo vendible en la pantalla de Venta'
                        '${forSale && (usesRecipe ? preparedCost : initialUnitCost) > 0 ? ' • Costo por $unit: $cur${(usesRecipe ? preparedCost : initialUnitCost).toStringAsFixed(4)}' : ''}',
                        style: const TextStyle(fontSize: 11)),
                    value: forSale,
                    onChanged: (v) => setState(() => forSale = v),
                  ),
                  if (forSale)
                    TextField(
                      controller: salePriceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Precio de venta por unidad'),
                    ),
                ],
              );
            },
          );
        },
      ),
      actionsBuilder: (ctx) => [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Guardar')),
      ],
    );

    if (saved != true || !context.mounted) return;

    final name = nameCtrl.text.trim();
    if (name.isEmpty) return;
    final salePrice = double.tryParse(salePriceCtrl.text) ?? 0;
    if (forSale && salePrice <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Captura el precio de venta por unidad')));
      return;
    }
    final barcode = barcodeCtrl.text.trim();
    final duplicate = materials
        .where((m) =>
            m.id != (existing?.id ?? '') && m.barcode.isNotEmpty && m.barcode == barcode)
        .firstOrNull;
    if (barcode.isNotEmpty && duplicate != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'El código ya pertenece a "${duplicate.name}" — ábrelo desde la lista')));
      return;
    }

    final latestMaterials =
        ref.read(rawMaterialsProvider).value ?? const <RawMaterial>[];
    final draft = usesRecipe ? draftRecipe() : const <RecipeItem>[];
    if (usesRecipe && draft.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Agrega al menos un ingrediente a la receta')));
      return;
    }
    // Anti-ciclos: un preparado no puede usarse a sí mismo ni formar ciclos.
    if (usesRecipe && existing != null) {
      final candidates = [
        for (final m in latestMaterials)
          if (m.id == existing.id)
            existing.copyWith(recipe: draft)
          else
            m,
      ];
      if (hasRecipeCycle(existing.id, candidates)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('No puede usarse a sí misma ni formar ciclos')));
        return;
      }
    }
    final initialQty = double.tryParse(qtyCtrl.text) ?? 0;
    final initialCost = double.tryParse(costCtrl.text) ?? 0;
    if (!usesRecipe &&
        existing == null &&
        (qtyCtrl.text.trim().isNotEmpty || costCtrl.text.trim().isNotEmpty) &&
        initialQty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('La cantidad comprada debe ser mayor a cero')));
      return;
    }

    final repo = await ref.read(repositoryProvider.future);
    try {
      final unitCost = usesRecipe
          ? recipeCost(draft, latestMaterials)
          : existing != null
              ? existing.unitCost
              : (initialQty > 0 ? initialCost / initialQty : 0.0);
      final shelfDays = (int.tryParse(shelfDaysCtrl.text) ?? 0).clamp(0, 3650);
      final id = await repo.saveRawMaterial(RawMaterial(
        id: existing?.id ?? '',
        name: name,
        unit: unit,
        currentStock: existing?.currentStock ?? 0,
        unitCost: unitCost,
        supplierName: supplierCtrl.text.trim(),
        barcode: barcode,
        availableForSale: forSale,
        salePrice: forSale ? salePrice : 0,
        recipe: usesRecipe ? draft : const [],
        shelfLifeDays: usesRecipe ? shelfDays : 0,
        createdAt: existing?.createdAt,
      ));
      // Primera compra del material simple recién creado.
      if (!usesRecipe && existing == null && initialQty > 0) {
        await repo.purchaseRawMaterial(
            RawMaterial(id: id, unit: unit), initialQty, initialCost);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error al guardar: $e')));
      }
    }
  }

  /// Registro de compra: cantidad en unidad base + costo total → unitCost.
  Future<void> _purchase(
      BuildContext context, WidgetRef ref, RawMaterial material) async {
    final qtyCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final cur = ref.read(settingsProvider).value?.currencySymbol ?? r'$';

    final saved = await showAppSheet<bool>(
      context: context,
      title: 'Compra: ${material.name}',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final qty = double.tryParse(qtyCtrl.text) ?? 0;
          final cost = double.tryParse(costCtrl.text) ?? 0;
          final unitCost = qty > 0 ? cost / qty : 0.0;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Stock actual: ${_fmt(material.currentStock)} ${material.unit}'),
              const SizedBox(height: 8),
              TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                      labelText: 'Cantidad comprada (${material.unit})',
                      hintText: material.unit == 'g'
                          ? 'Ej. 1000 para 1 kg'
                          : material.unit == 'ml'
                              ? 'Ej. 1000 para 1 L'
                              : 'Ej. 50 piezas'),
                  onChanged: (_) => setState(() {})),
              TextField(
                  controller: costCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      InputDecoration(labelText: 'Costo total ($cur)'),
                  onChanged: (_) => setState(() {})),
              const SizedBox(height: 8),
              Text(
                unitCost > 0
                    ? 'Costo por ${material.unit}: $cur${unitCost.toStringAsFixed(4)}'
                    : 'El costo por unidad se calcula automáticamente',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                  'Nuevo stock: ${_fmt(material.currentStock + qty)} ${material.unit}'),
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
            child: const Text('Registrar compra')),
      ],
    );

    if (saved != true || !context.mounted) return;
    final qty = double.tryParse(qtyCtrl.text) ?? 0;
    final cost = double.tryParse(costCtrl.text) ?? 0;
    if (qty <= 0) return;
    final repo = await ref.read(repositoryProvider.future);
    try {
      await repo.purchaseRawMaterial(material, qty, cost);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Compra registrada')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  /// Fabricación de un preparado: valida ingredientes, descuenta y crea lote.
  Future<void> _producePrepared(
      BuildContext context, WidgetRef ref, RawMaterial material) async {
    final materials =
        ref.read(rawMaterialsProvider).value ?? const <RawMaterial>[];
    final batches =
        ref.read(productionBatchesProvider).value ?? const [];
    final unitsCtrl = TextEditingController(text: '1');

    final saved = await showAppSheet<bool>(
      context: context,
      title: 'Fabricar: ${material.name}',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final units = double.tryParse(unitsCtrl.text) ?? 0;
          final issues = recipeIssues(material.recipe, materials, units: units);
          final now = DateTime.now();
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: unitsCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                    labelText: 'Unidades a fabricar (${material.unit})'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              const Text('Ingredientes necesarios:',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              for (final item in material.recipe)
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
              for (final issue in issues)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('• ${issue.message}',
                      style: const TextStyle(
                          color: Colors.red, fontWeight: FontWeight.bold)),
                ),
              // Advertencia de ingredientes por vencer/vencidos.
              for (final item in material.recipe)
                Builder(builder: (_) {
                  final legend = activeExpiryLegend(batches, item.materialId, now);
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
              if (material.shelfLifeDays > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Este preparado caduca en ${material.shelfLifeDays} días.',
                    style: const TextStyle(fontSize: 11),
                  ),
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
            child: const Text('Fabricar')),
      ],
    );

    if (saved != true || !context.mounted) return;
    final units = double.tryParse(unitsCtrl.text) ?? 0;
    if (units <= 0) return;
    final issues = recipeIssues(material.recipe, materials, units: units);
    if (issues.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('No se puede fabricar: ${issues.first.message}')));
      return;
    }
    final repo = await ref.read(repositoryProvider.future);
    try {
      await repo.produceMaterialBatch(material, materials, units);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Fabricado: +$units ${material.unit} de ${material.name}')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error al fabricar: $e')));
      }
    }
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, RawMaterial m) async {
    final ok = await showAppSheet<bool>(
      context: context,
      title: 'Eliminar',
      builder: (ctx) =>
          Text("¿Eliminar '${m.name}'? Las recetas que lo usan quedarán sin ingrediente."),
      actionsBuilder: (ctx) => [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar')),
      ],
    );
    if (ok == true) {
      final repo = await ref.read(repositoryProvider.future);
      await repo.deleteRawMaterial(m.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final materialsAsync = ref.watch(rawMaterialsProvider);
    final batches = ref.watch(productionBatchesProvider).value ?? const [];
    final cur = ref.watch(settingsProvider).value?.currencySymbol ?? r'$';
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Materia Prima'),
        actions: [
          IconButton(
            key: const Key('scan_register_material_button'),
            tooltip: 'Escanear para registrar',
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () => _scanToRegister(context, ref),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add_material_fab'),
        onPressed: () => _editMaterial(context, ref),
        child: const Icon(Icons.add),
      ),
      body: materialsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (materials) {
          if (materials.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                    'Registra tu materia prima (camarón, limón, chile…).\n'
                    'Luego podrás crear preparados y recetas para tus productos.',
                    textAlign: TextAlign.center),
              ),
            );
          }
          return ListView.builder(
            itemCount: materials.length,
            itemBuilder: (ctx, i) {
              final m = materials[i];
              final legend = activeExpiryLegend(batches, m.id, now);
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: ListTile(
                  leading: Icon(
                    m.unit == 'pza'
                        ? Icons.inventory_2
                        : m.unit == 'g'
                            ? Icons.scale
                            : Icons.water_drop,
                  ),
                  title: Text(m.name),
                  subtitle: Text(
                      'Stock: ${_fmt(m.currentStock)} ${m.unit}'
                      '${m.isPrepared ? ' • Preparado' : ''}'
                      '${m.barcode.isNotEmpty ? ' • Código ${m.barcode}' : ''}'
                      '${m.availableForSale ? ' • En venta: $cur${m.salePrice.toStringAsFixed(2)}' : ''}'
                      '${legend != null ? ' • ${legend.label}' : ''}',
                      style: legend != null ? TextStyle(color: legend.color) : null),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('$cur${m.unitCost.toStringAsFixed(4)}/${m.unit}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 12)),
                          Text(
                              '≈ $cur${(m.currentStock * m.unitCost).toStringAsFixed(2)}',
                              style: const TextStyle(fontSize: 11)),
                        ],
                      ),
                      IconButton(
                        key: Key('purchase_material_${m.id}'),
                        tooltip: 'Registrar compra',
                        icon: const Icon(Icons.shopping_cart_outlined),
                        onPressed: () => _purchase(context, ref, m),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Acciones',
                        icon: const Icon(Icons.more_vert, size: 20),
                        onSelected: (v) {
                          if (v == 'produce') {
                            _producePrepared(context, ref, m);
                          } else if (v == 'batches') {
                            showBatchesSheet(context, ref,
                                targetType: 'material',
                                targetId: m.id,
                                title: 'Lotes: ${m.name}');
                          }
                        },
                        itemBuilder: (_) => [
                          if (m.isPrepared)
                            const PopupMenuItem(
                                value: 'produce', child: Text('Fabricar')),
                          const PopupMenuItem(
                              value: 'batches', child: Text('Lotes y caducidad')),
                        ],
                      ),
                    ],
                  ),
                  onTap: () => _editMaterial(context, ref, m),
                  onLongPress: () => _confirmDelete(context, ref, m),
                ),
              );
            },
          );
        },
      ),
    );
  }
}