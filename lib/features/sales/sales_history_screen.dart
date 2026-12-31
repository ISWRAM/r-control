import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/product.dart';
import '../../models/sale.dart';
import '../../providers/providers.dart';
import 'ticket_receipt_dialog.dart';

class SalesHistoryScreen extends ConsumerWidget {
  const SalesHistoryScreen({super.key});

  /// Diálogo de devolución — port de ProcessRefundDialog en Kotlin:
  /// producto a re-ingresar, cantidad, monto y motivo.
  Future<void> _processRefund(BuildContext context, WidgetRef ref, Sale sale) async {
    final products = ref.read(productsProvider).value ?? const <Product>[];
    final qtyCtrl = TextEditingController(text: '1');
    final amountCtrl = TextEditingController(text: sale.total.toStringAsFixed(2));
    final reasonCtrl = TextEditingController();
    Product? chosen;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Procesar Devolución de Venta'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Venta original: ${sale.invoiceNumber}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(sale.itemsSummary,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: chosen?.id,
                  decoration: const InputDecoration(
                      labelText: 'Producto a re-ingresar al stock'),
                  items: products
                      .map((p) => DropdownMenuItem(
                          value: p.id,
                          child: Text('${p.name} (stock: ${p.currentStock.toStringAsFixed(0)})',
                              overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) => setState(
                      () => chosen = products.where((p) => p.id == v).firstOrNull),
                ),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: qtyCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Cant. devuelta'))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: TextField(
                            controller: amountCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Monto a devolver'))),
                  ],
                ),
                TextField(
                    controller: reasonCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Motivo de la devolución')),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmar devolución'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final repo = await ref.read(repositoryProvider.future);
    final refundAmt = double.tryParse(amountCtrl.text) ?? sale.total;
    final qty = double.tryParse(qtyCtrl.text) ?? 1.0;
    final refundSale = Sale(
      invoiceNumber: 'DEV-${DateTime.now().millisecondsSinceEpoch % 1000000}',
      clientId: sale.clientId,
      clientName: sale.clientName,
      clientTaxId: sale.clientTaxId,
      itemsSummary:
          'DEVOLUCIÓN: ${chosen?.name ?? "Producto"} x$qty\nMotivo: ${reasonCtrl.text}',
      subtotal: refundAmt,
      tax: 0.0,
      total: refundAmt,
      paymentMethod: 'DEVOLUCION',
      amountPaid: refundAmt,
      isRefund: true,
      originalSaleId: sale.id,
      refundReason: reasonCtrl.text,
    );
    try {
      await repo.recordRefund(
        refundSale,
        chosen == null ? const [] : [(product: chosen!, quantity: qty)],
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Devolución registrada')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error en devolución: $e')));
      }
    }
  }

  void _showTicket(BuildContext context, WidgetRef ref, Sale sale) {
    final settings = ref.read(settingsProvider).value;
    if (settings == null) return;
    showTicketReceiptDialog(
      context,
      sale,
      settings,
      onRequestReturn: () => _processRefund(context, ref, sale),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salesAsync = ref.watch(salesProvider);
    final settings = ref.watch(settingsProvider).value;
    final cur = settings?.currencySymbol ?? r'$';
    final fmt = DateFormat('dd/MM/yy HH:mm');

    return Scaffold(
      appBar: AppBar(title: const Text('Historial de ventas')),
      body: salesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (sales) {
          final sorted = [...sales]
            ..sort((a, b) => (b.createdAt?.millisecondsSinceEpoch ?? 0)
                .compareTo(a.createdAt?.millisecondsSinceEpoch ?? 0));
          if (sorted.isEmpty) {
            return const Center(child: Text('Sin ventas registradas'));
          }
          return ListView.builder(
            itemCount: sorted.length,
            itemBuilder: (ctx, i) {
              final s = sorted[i];
              final date = s.createdAt?.toDate();
              return ListTile(
                leading:
                    Icon(s.isRefund ? Icons.assignment_return : Icons.receipt),
                title:
                    Text(s.invoiceNumber.isEmpty ? '(sin folio)' : s.invoiceNumber),
                subtitle: Text(
                    '${date != null ? fmt.format(date) : ''} • ${s.paymentMethod}\n${s.itemsSummary}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                isThreeLine: true,
                trailing: Text(
                  '${s.isRefund ? "-" : ""}$cur${s.total.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: s.isRefund ? Colors.red : null,
                  ),
                ),
                onTap: () => _showTicket(context, ref, s),
              );
            },
          );
        },
      ),
    );
  }
}
