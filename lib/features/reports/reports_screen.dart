import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../providers/providers.dart';
import '../../util/sales_analytics.dart';

/// Port de ReportsScreen + SalesAnalytics: filtro por período, ventas
/// brutas, devoluciones, gastos, ganancia real y productos más vendidos.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  String _period = 'Mes';
  String _topBy = 'Cantidad';

  DateTime _fromDate() {
    final now = DateTime.now();
    return switch (_period) {
      'Hoy' => DateTime(now.year, now.month, now.day),
      'Semana' => DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: now.weekday - 1)),
      'Mes' => DateTime(now.year, now.month),
      _ => DateTime.fromMillisecondsSinceEpoch(0),
    };
  }

  @override
  Widget build(BuildContext context) {
    final sales = ref.watch(salesProvider).value ?? const [];
    final expenses = ref.watch(expensesProvider).value ?? const [];
    final products = ref.watch(productsProvider).value ?? const [];
    final settings = ref.watch(settingsProvider).value;
    final cur = settings?.currencySymbol ?? r'$';
    final fmt = DateFormat('dd/MM/yy HH:mm');

    final from = _fromDate();
    final periodSales = sales
        .where((s) => s.createdAt?.toDate().isAfter(from) ?? false)
        .toList();
    final periodExpenses = expenses
        .where((e) => e.createdAt?.toDate().isAfter(from) ?? false)
        .toList();

    final gross =
        periodSales.where((s) => !s.isRefund).fold(0.0, (a, s) => a + s.total);
    final refunds =
        periodSales.where((s) => s.isRefund).fold(0.0, (a, s) => a + s.total);
    final expensesTotal = periodExpenses.fold(0.0, (a, e) => a + e.amount);
    final profit = SalesAnalytics.realizedProfit(periodSales, products);
    final stats = SalesAnalytics.itemSalesStats(periodSales);
    final top = stats.entries.toList()
      ..sort((a, b) => _topBy == 'Cantidad'
          ? b.value.$1.compareTo(a.value.$1)
          : b.value.$2.compareTo(a.value.$2));

    final recent = [...periodSales]
      ..sort((a, b) => (b.createdAt?.millisecondsSinceEpoch ?? 0)
          .compareTo(a.createdAt?.millisecondsSinceEpoch ?? 0));

    Widget metric(String title, String value, {Color? color, String? sub}) =>
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                  Text(value,
                      style: TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16, color: color)),
                  if (sub != null)
                    Text(sub, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                ],
              ),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reportes'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Hoy', label: Text('Hoy')),
                ButtonSegment(value: 'Semana', label: Text('Semana')),
                ButtonSegment(value: 'Mes', label: Text('Mes')),
                ButtonSegment(value: 'Todo', label: Text('Todo')),
              ],
              selected: {_period},
              onSelectionChanged: (s) => setState(() => _period = s.first),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            metric('Ventas brutas', '$cur${gross.toStringAsFixed(2)}',
                sub: '${periodSales.where((s) => !s.isRefund).length} transacciones'),
            metric('Devoluciones', '$cur${refunds.toStringAsFixed(2)}',
                color: refunds > 0 ? Colors.red : null,
                sub: '${periodSales.where((s) => s.isRefund).length} devoluciones'),
          ]),
          Row(children: [
            metric('Gastos', '$cur${expensesTotal.toStringAsFixed(2)}',
                sub: '${periodExpenses.length} registros'),
            metric('Ganancia real', '$cur${profit.toStringAsFixed(2)}',
                color: profit >= 0 ? Colors.green : Colors.red,
                sub: 'precio - costo de lo vendido'),
          ]),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text('Productos más vendidos',
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              SegmentedButton<String>(
                style: const ButtonStyle(
                    visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(value: 'Cantidad', label: Text('Cant.')),
                  ButtonSegment(value: 'Valor', label: Text(r'$')),
                ],
                selected: {_topBy},
                onSelectionChanged: (s) => setState(() => _topBy = s.first),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (top.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Sin ventas en el período',
                  style: TextStyle(color: Colors.grey)),
            )
          else
            ...top.take(10).map((e) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.trending_up, size: 18),
                  title: Text(e.key, overflow: TextOverflow.ellipsis),
                  trailing: Text(_topBy == 'Cantidad'
                      ? '${e.value.$1.toStringAsFixed(0)} uds'
                      : '$cur${e.value.$2.toStringAsFixed(2)}'),
                )),
          const SizedBox(height: 16),
          Text('Ventas recientes', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...recent.take(10).map((s) {
            final d = s.createdAt?.toDate();
            return ListTile(
              dense: true,
              leading: Icon(s.isRefund ? Icons.assignment_return : Icons.receipt,
                  size: 18),
              title: Text(s.invoiceNumber.isEmpty ? '(sin folio)' : s.invoiceNumber),
              subtitle: Text(d != null ? fmt.format(d) : ''),
              trailing: Text(
                  '${s.isRefund ? "-" : ""}$cur${s.total.toStringAsFixed(2)}'),
            );
          }),
        ],
      ),
    );
  }
}
