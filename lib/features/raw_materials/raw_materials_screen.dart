import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/raw_material.dart';
import '../../providers/providers.dart';
import '../../util/app_sheet.dart';
import '../pos/barcode_scanner_screen.dart';

/// Materia prima para recetas: stock por unidad base (pza/g/ml), costo por
/// unidad calculado en cada compra y seguimiento de existencias.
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
    final cur = ref.read(settingsProvider).value?.currencySymbol ?? r'$';
    String unit = existing?.unit ?? 'g';
    var forSale = existing?.availableForSale ?? false;

    final saved = await showAppSheet<bool>(
      context: context,
      title: existing == null ? 'Nueva materia prima' : 'Editar materia prima',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final initialQty = double.tryParse(qtyCtrl.text) ?? 0;
          final initialCost = double.tryParse(costCtrl.text) ?? 0;
          final initialUnitCost =
              initialQty > 0 ? initialCost / initialQty : (existing?.unitCost ?? 0);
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
              if (existing == null) ...[
                const Divider(height: 20),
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
              const Divider(height: 20),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Disponible para venta en el menú'),
                subtitle: Text(
                    'Aparece como artículo vendible en la pantalla de Venta'
                    '${forSale && initialUnitCost > 0 ? ' • Costo por $unit: $cur${initialUnitCost.toStringAsFixed(4)}' : ''}',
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
    final initialQty = double.tryParse(qtyCtrl.text) ?? 0;
    final initialCost = double.tryParse(costCtrl.text) ?? 0;
    if (existing == null &&
        (qtyCtrl.text.trim().isNotEmpty || costCtrl.text.trim().isNotEmpty) &&
        initialQty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('La cantidad comprada debe ser mayor a cero')));
      return;
    }

    final repo = await ref.read(repositoryProvider.future);
    try {
      final unitCost = existing != null
          ? existing.unitCost
          : (initialQty > 0 ? initialCost / initialQty : 0.0);
      final id = await repo.saveRawMaterial(RawMaterial(
        id: existing?.id ?? '',
        name: name,
        unit: unit,
        supplierName: supplierCtrl.text.trim(),
        currentStock: existing?.currentStock ?? 0,
        unitCost: unitCost,
        barcode: barcode,
        availableForSale: forSale,
        salePrice: forSale ? salePrice : 0,
        createdAt: existing?.createdAt,
      ));
      // Primera compra del material recién creado: reutiliza el flujo de
      // compras (suma stock y recalcula unitCost) con el ID generado.
      if (existing == null && initialQty > 0) {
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
    final cur = ref.watch(settingsProvider).value?.currencySymbol ?? r'$';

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
                    'Luego podrás crear recetas en tus productos y calcular su costo.',
                    textAlign: TextAlign.center),
              ),
            );
          }
          return ListView.builder(
            itemCount: materials.length,
            itemBuilder: (ctx, i) {
              final m = materials[i];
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
                      '${m.barcode.isNotEmpty ? ' • Código ${m.barcode}' : ''}'
                      '${m.supplierName.isNotEmpty ? ' • ${m.supplierName}' : ''}'
                      '${m.availableForSale ? ' • En venta: $cur${m.salePrice.toStringAsFixed(2)}' : ''}'),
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