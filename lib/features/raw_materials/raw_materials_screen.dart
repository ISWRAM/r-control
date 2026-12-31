import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/raw_material.dart';
import '../../providers/providers.dart';
import '../../util/app_sheet.dart';

/// Materia prima para recetas: stock por unidad base (pza/g/ml), costo por
/// unidad calculado en cada compra y seguimiento de existencias.
class RawMaterialsScreen extends ConsumerWidget {
  const RawMaterialsScreen({super.key});

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

  Future<void> _editMaterial(BuildContext context, WidgetRef ref,
      [RawMaterial? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final supplierCtrl =
        TextEditingController(text: existing?.supplierName ?? '');
    final salePriceCtrl = TextEditingController(
        text: existing != null && existing.salePrice > 0
            ? existing.salePrice.toStringAsFixed(2)
            : '');
    String unit = existing?.unit ?? 'g';
    var forSale = existing?.availableForSale ?? false;

    final saved = await showAppSheet<bool>(
      context: context,
      title: existing == null ? 'Nueva materia prima' : 'Editar materia prima',
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Column(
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
                decoration: const InputDecoration(
                    labelText: 'Proveedor (opcional)')),
            if (existing == null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                    'El stock y el costo por unidad se calculan al registrar la primera compra.',
                    style: TextStyle(fontSize: 12)),
              ),
            const Divider(height: 20),
            // Venta directa en el POS (ej. vasos, bolsas desechables).
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Disponible para venta en el menú'),
              subtitle: const Text(
                  'Aparece como artículo vendible en la pantalla de Venta',
                  style: TextStyle(fontSize: 11)),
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
        ),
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
    final repo = await ref.read(repositoryProvider.future);
    try {
      await repo.saveRawMaterial(RawMaterial(
        id: existing?.id ?? '',
        name: nameCtrl.text.trim(),
        unit: unit,
        supplierName: supplierCtrl.text.trim(),
        currentStock: existing?.currentStock ?? 0,
        unitCost: existing?.unitCost ?? 0,
        availableForSale: forSale,
        salePrice: forSale
            ? (double.tryParse(salePriceCtrl.text) ?? 0)
            : 0,
        createdAt: existing?.createdAt,
      ));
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
      appBar: AppBar(title: const Text('Materia Prima')),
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
                      '${m.supplierName.isNotEmpty ? ' • ${m.supplierName}' : ''}'
                      '${m.availableForSale ? ' • En venta: $cur${m.salePrice.toStringAsFixed(2)}' : ''}'),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('$cur${m.unitCost.toStringAsFixed(4)}/${m.unit}',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 12)),
                      Text('≈ $cur${(m.currentStock * m.unitCost).toStringAsFixed(2)}',
                          style: const TextStyle(fontSize: 11)),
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
      // Botón de compra por material: en la tarjeta hay acción al tocar
      // editar; la compra se hace desde aquí mediante el menú inferior.
      bottomNavigationBar: materialsAsync.value != null &&
              materialsAsync.value!.isNotEmpty
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.icon(
                  key: const Key('purchase_material_button'),
                  icon: const Icon(Icons.shopping_cart),
                  label: const Text('Registrar compra'),
                  onPressed: () async {
                    final materials = materialsAsync.value!;
                    final m = await showAppSheet<RawMaterial>(
                      context: context,
                      title: '¿De qué materia prima compras?',
                      builder: (ctx) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final m in materials)
                            ListTile(
                              title: Text(m.name),
                              subtitle: Text(
                                  '${_fmt(m.currentStock)} ${m.unit}'),
                              onTap: () => Navigator.pop(ctx, m),
                            ),
                        ],
                      ),
                    );
                    if (m != null && context.mounted) {
                      await _purchase(context, ref, m);
                    }
                  },
                ),
              ),
            )
          : null,
    );
  }
}
