import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/product.dart';
import '../../models/sale.dart';
import '../../providers/providers.dart';
import '../../util/app_sheet.dart';
import '../../util/sales_analytics.dart';
import 'ticket_receipt_dialog.dart';

class SalesHistoryScreen extends ConsumerStatefulWidget {
  const SalesHistoryScreen({super.key});

  @override
  ConsumerState<SalesHistoryScreen> createState() => _SalesHistoryScreenState();
}

class _SalesHistoryScreenState extends ConsumerState<SalesHistoryScreen> {
  static const _pageSize = 20;

  String _period = 'Todo';
  DateTimeRange? _range;
  int _visible = _pageSize;

  void _setPeriod(String p) {
    setState(() {
      _period = p;
      _visible = _pageSize;
    });
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
      initialDateRange: _range,
      helpText: 'Filtrar ventas por rango de fechas',
    );
    if (range != null) {
      setState(() {
        _range = range;
        _period = 'Rango';
        _visible = _pageSize;
      });
    }
  }

  bool _inPeriod(Sale s) {
    if (_period == 'Todo') return true;
    final date = s.createdAt?.toDate();
    if (date == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return switch (_period) {
      'Hoy' => !date.isBefore(today),
      '7 días' => !date.isBefore(today.subtract(const Duration(days: 7))),
      '30 días' => !date.isBefore(today.subtract(const Duration(days: 30))),
      'Rango' => _range == null ||
          (!date.isBefore(
                  DateTime(_range!.start.year, _range!.start.month, _range!.start.day)) &&
              date.isBefore(DateTime(_range!.end.year, _range!.end.month,
                      _range!.end.day)
                  .add(const Duration(days: 1)))),
      _ => true,
    };
  }

  /// Devolución con selección de productos del ticket: parsea itemsSummary
  /// ("Nx nombre @ $precio = $total"), permite marcar qué artículos vuelven
  /// y con qué cantidad, y calcula el monto automáticamente.
  Future<void> _processRefund(BuildContext context, WidgetRef ref, Sale sale) async {
    final products = ref.read(productsProvider).value ?? const <Product>[];
    final cur = ref.read(settingsProvider).value?.currencySymbol ?? r'$';
    final reasonCtrl = TextEditingController();

    // Artículos del ticket: si no se puede parsear ninguno, cae al monto total.
    final lines = sale.itemsSummary
        .split('\n')
        .map(SalesAnalytics.parseSoldLine)
        .whereType<SoldLine>()
        .toList();
    final selected = [for (final _ in lines) false];
    final qtyCtrls = [
      for (final l in lines)
        TextEditingController(text: l.quantity.toStringAsFixed(0))
    ];

    final confirmed = await showAppSheet<bool>(
      context: context,
      title: 'Procesar Devolución de Venta',
      actionsBuilder: (ctx) => [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Confirmar devolución'),
        ),
      ],
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          double amount = 0;
          for (var i = 0; i < lines.length; i++) {
            if (!selected[i]) continue;
            final qty = double.tryParse(qtyCtrls[i].text) ?? 0;
            final unitPrice =
                lines[i].quantity > 0 ? lines[i].total / lines[i].quantity : 0.0;
            amount += qty * unitPrice;
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Venta original: ${sale.invoiceNumber}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('Selecciona los productos a devolver:'),
              const SizedBox(height: 4),
              for (var i = 0; i < lines.length; i++)
                Card(
                  color: selected[i]
                      ? Theme.of(ctx).colorScheme.errorContainer
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    child: Row(
                      children: [
                        Checkbox(
                          value: selected[i],
                          onChanged: (v) =>
                              setState(() => selected[i] = v ?? false),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(lines[i].name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis),
                              Text(
                                  'Vendidos: ${lines[i].quantity} • $cur${lines[i].total.toStringAsFixed(2)}',
                                  style: const TextStyle(fontSize: 11)),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 72,
                          child: TextField(
                            controller: qtyCtrls[i],
                            enabled: selected[i],
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'Cant.'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (lines.isEmpty)
                Text('Monto total de la venta: $cur${sale.total.toStringAsFixed(2)}'),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Monto a devolver: $cur${lines.isEmpty ? sale.total.toStringAsFixed(2) : amount.toStringAsFixed(2)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              TextField(
                  controller: reasonCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Motivo de la devolución')),
            ],
          );
        },
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final repo = await ref.read(repositoryProvider.future);
    if (!context.mounted) return;

    // Cantidades validadas contra lo vendido y monto final.
    double refundAmt = 0;
    final returnedItems = <({Product product, double quantity})>[];
    final summaryLines = <String>[];
    for (var i = 0; i < lines.length; i++) {
      if (!selected[i]) continue;
      final qty = (double.tryParse(qtyCtrls[i].text) ?? 0)
          .clamp(0.0, lines[i].quantity);
      if (qty <= 0) continue;
      final unitPrice =
          lines[i].quantity > 0 ? lines[i].total / lines[i].quantity : 0.0;
      refundAmt += qty * unitPrice;
      summaryLines.add('DEVOLUCIÓN: ${lines[i].name} x$qty');
      final match = products
          .where((p) => p.name.trim() == lines[i].name.trim())
          .firstOrNull;
      if (match != null) {
        returnedItems.add((product: match, quantity: qty));
      }
    }
    if (lines.isEmpty) refundAmt = sale.total;
    if (returnedItems.isEmpty && summaryLines.isEmpty && lines.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Selecciona al menos un producto con cantidad > 0')));
      return;
    }

    final refundSale = Sale(
      invoiceNumber: 'DEV-${DateTime.now().millisecondsSinceEpoch % 1000000}',
      clientId: sale.clientId,
      clientName: sale.clientName,
      clientTaxId: sale.clientTaxId,
      itemsSummary:
          '${summaryLines.join('\n')}${summaryLines.isNotEmpty ? '\n' : ''}Motivo: ${reasonCtrl.text}',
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
      await repo.recordRefund(refundSale, returnedItems);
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
  Widget build(BuildContext context) {
    final salesAsync = ref.watch(salesProvider);
    final settings = ref.watch(settingsProvider).value;
    final cur = settings?.currencySymbol ?? r'$';
    final fmt = DateFormat('dd/MM/yy HH:mm');

    return Scaffold(
      appBar: AppBar(title: const Text('Historial de ventas')),
      body: Column(
        children: [
          // Filtro por período / rango de fechas
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              children: [
                for (final p in ['Hoy', '7 días', '30 días', 'Todo'])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FilterChip(
                      label: Text(p),
                      selected: _period == p,
                      onSelected: (_) => _setPeriod(p),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ActionChip(
                    avatar: const Icon(Icons.date_range, size: 18),
                    label: Text(_period == 'Rango' && _range != null
                        ? '${DateFormat('dd/MM').format(_range!.start)}–${DateFormat('dd/MM').format(_range!.end)}'
                        : 'Rango'),
                    onPressed: _pickRange,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: salesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (sales) {
                final sorted = [...sales]
                  ..sort((a, b) => (b.createdAt?.millisecondsSinceEpoch ?? 0)
                      .compareTo(a.createdAt?.millisecondsSinceEpoch ?? 0));
                final filtered = sorted.where(_inPeriod).toList();
                if (filtered.isEmpty) {
                  return Center(
                    child: Text(_period == 'Todo'
                        ? 'Sin ventas registradas'
                        : 'Sin ventas en este período'),
                  );
                }
                final page = filtered.take(_visible).toList();
                return ListView.builder(
                  itemCount: page.length + (filtered.length > page.length ? 1 : 0),
                  itemBuilder: (ctx, i) {
                    if (i == page.length) {
                      return Padding(
                        padding: const EdgeInsets.all(12),
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.expand_more),
                          label: Text(
                              'Cargar más (${filtered.length - page.length} restantes)'),
                          onPressed: () =>
                              setState(() => _visible += _pageSize),
                        ),
                      );
                    }
                    final s = page[i];
                    final date = s.createdAt?.toDate();
                    return ListTile(
                      leading: Icon(
                          s.isRefund ? Icons.assignment_return : Icons.receipt),
                      title: Text(s.invoiceNumber.isEmpty
                          ? '(sin folio)'
                          : s.invoiceNumber),
                      subtitle: Text(
                          '${date != null ? fmt.format(date) : ''} • ${s.paymentMethod}'
                          '${s.cardLast4.isNotEmpty ? ' ••${s.cardLast4}' : ''}'
                          '${s.transferFolio.isNotEmpty ? ' · Folio ${s.transferFolio}' : ''}\n${s.itemsSummary}',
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
          ),
        ],
      ),
    );
  }
}
