import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/expense.dart';
import '../../providers/providers.dart';

const _categories = ['SERVICIOS', 'ALQUILER', 'NOMINA', 'MANTENIMIENTO', 'COMPRA_STOCK', 'OTROS'];

class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  Future<void> _editExpense(BuildContext context, WidgetRef ref, [Expense? existing]) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final amountCtrl = TextEditingController(
        text: existing != null ? existing.amount.toStringAsFixed(2) : '');
    String category = existing?.category ?? 'OTROS';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Nuevo gasto' : 'Editar gasto'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Concepto')),
              TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Monto')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Categoría'),
                items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (v) => setState(() => category = v ?? 'OTROS'),
              ),
            ],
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
    try {
      await repo.saveExpense(Expense(
        id: existing?.id ?? '',
        userId: existing?.userId ?? '',
        title: titleCtrl.text.trim(),
        category: category,
        amount: double.tryParse(amountCtrl.text) ?? 0,
        notes: existing?.notes ?? '',
        createdAt: existing?.createdAt ?? Timestamp.now(),
      ));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al guardar: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expensesAsync = ref.watch(expensesProvider);
    final settings = ref.watch(settingsProvider).value;
    final cur = settings?.currencySymbol ?? r'$';
    final fmt = DateFormat('dd/MM/yy');

    return Scaffold(
      appBar: AppBar(title: const Text('Gastos')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editExpense(context, ref),
        child: const Icon(Icons.add),
      ),
      body: expensesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (expenses) {
          final sorted = [...expenses]
            ..sort((a, b) => (b.createdAt?.millisecondsSinceEpoch ?? 0)
                .compareTo(a.createdAt?.millisecondsSinceEpoch ?? 0));
          if (sorted.isEmpty) return const Center(child: Text('Sin gastos registrados'));
          return ListView.builder(
            itemCount: sorted.length,
            itemBuilder: (ctx, i) {
              final e = sorted[i];
              final date = e.createdAt?.toDate();
              return ListTile(
                leading: const Icon(Icons.money_off),
                title: Text(e.title),
                subtitle: Text('${e.category}${date != null ? ' • ${fmt.format(date)}' : ''}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$cur${e.amount.toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final repo = await ref.read(repositoryProvider.future);
                        await repo.deleteExpense(e.id);
                      },
                    ),
                  ],
                ),
                onTap: () => _editExpense(context, ref, e),
              );
            },
          );
        },
      ),
    );
  }
}
