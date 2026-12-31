import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/purchase_order.dart';
import '../../providers/providers.dart';

const _statuses = ['PENDIENTE', 'RECIBIDO', 'CANCELADO'];

class PurchaseOrdersScreen extends ConsumerWidget {
  const PurchaseOrdersScreen({super.key});

  Future<void> _editOrder(BuildContext context, WidgetRef ref, [PurchaseOrder? existing]) async {
    final suppliers = ref.read(suppliersProvider).value ?? const [];
    final numberCtrl = TextEditingController(text: existing?.orderNumber ?? '');
    final itemsCtrl = TextEditingController(text: existing?.itemsSummary ?? '');
    final totalCtrl = TextEditingController(
        text: existing != null ? existing.totalAmount.toStringAsFixed(2) : '');
    String? supplierId = existing?.supplierId.isNotEmpty == true ? existing!.supplierId : null;
    String status = existing?.status ?? 'PENDIENTE';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Nueva orden' : 'Editar orden'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: supplierId,
                  decoration: const InputDecoration(labelText: 'Proveedor'),
                  items: suppliers
                      .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                      .toList(),
                  onChanged: (v) => setState(() => supplierId = v),
                ),
                TextField(controller: numberCtrl, decoration: const InputDecoration(labelText: 'Folio')),
                TextField(controller: itemsCtrl, decoration: const InputDecoration(labelText: 'Artículos'), maxLines: 2),
                TextField(controller: totalCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Total')),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Estado'),
                  items: _statuses.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                  onChanged: (v) => setState(() => status = v ?? 'PENDIENTE'),
                ),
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

    if (saved != true || !context.mounted) return;
    final repo = await ref.read(repositoryProvider.future);
    final supplier = suppliers.where((s) => s.id == supplierId).firstOrNull;
    try {
      await repo.savePurchaseOrder(PurchaseOrder(
        id: existing?.id ?? '',
        userId: existing?.userId ?? '',
        supplierId: supplier?.id ?? '',
        supplierName: supplier?.name ?? existing?.supplierName ?? '',
        orderNumber: numberCtrl.text.trim(),
        itemsSummary: itemsCtrl.text.trim(),
        totalAmount: double.tryParse(totalCtrl.text) ?? 0,
        status: status,
        notes: existing?.notes ?? '',
        createdAt: existing?.createdAt,
      ));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al guardar: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(purchaseOrdersProvider);
    final settings = ref.watch(settingsProvider).value;
    final cur = settings?.currencySymbol ?? r'$';

    return Scaffold(
      appBar: AppBar(title: const Text('Órdenes de compra')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editOrder(context, ref),
        child: const Icon(Icons.add),
      ),
      body: ordersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (orders) => orders.isEmpty
            ? const Center(child: Text('Sin órdenes registradas'))
            : ListView.builder(
                itemCount: orders.length,
                itemBuilder: (ctx, i) {
                  final o = orders[i];
                  final color = switch (o.status) {
                    'RECIBIDO' => Colors.green,
                    'CANCELADO' => Colors.red,
                    _ => Colors.orange,
                  };
                  return ListTile(
                    leading: Icon(Icons.shopping_bag, color: color),
                    title: Text('${o.orderNumber.isEmpty ? '(sin folio)' : o.orderNumber} — ${o.supplierName}'),
                    subtitle: Text('${o.status}${o.itemsSummary.isNotEmpty ? '\n${o.itemsSummary}' : ''}',
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    isThreeLine: o.itemsSummary.isNotEmpty,
                    trailing: Text('$cur${o.totalAmount.toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    onTap: () => _editOrder(context, ref, o),
                  );
                },
              ),
      ),
    );
  }
}
