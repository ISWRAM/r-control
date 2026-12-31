import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/production_batch.dart';
import '../../providers/providers.dart';
import '../../util/app_sheet.dart';
import '../../util/production_utils.dart';

/// Lotes de producción de un preparado o producto con receta: fecha,
/// cantidad restante, caducidad y descarte.
Future<void> showBatchesSheet(
  BuildContext context,
  WidgetRef ref, {
  required String targetType,
  required String targetId,
  required String title,
}) {
  return showAppSheet(
    context: context,
    title: title,
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final batches = ref.watch(productionBatchesProvider).value ??
            const <ProductionBatch>[];
        final mine = batches
            .where((b) =>
                b.targetType == targetType && b.targetId == targetId)
            .toList()
          ..sort((a, b) => (b.producedAt?.millisecondsSinceEpoch ?? 0)
              .compareTo(a.producedAt?.millisecondsSinceEpoch ?? 0));
        final fmt = DateFormat('dd/MM/yy HH:mm');
        final now = DateTime.now();
        if (mine.isEmpty) {
          return const Text('Sin lotes registrados.');
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final b in mine) _BatchTile(batch: b, fmt: fmt, now: now),
          ],
        );
      },
    ),
  );
}

class _BatchTile extends ConsumerWidget {
  const _BatchTile({required this.batch, required this.fmt, required this.now});

  final ProductionBatch batch;
  final DateFormat fmt;
  final DateTime now;

  String _fmtQty(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

  Future<void> _discard(BuildContext context, WidgetRef ref) async {
    final qtyCtrl = TextEditingController(
        text: batch.remaining.toStringAsFixed(0));
    final confirmed = await showAppSheet<bool>(
      context: context,
      title: 'Desechar lote',
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              'Lote de ${batch.targetName} producido el '
              '${fmt.format(batch.producedAt?.toDate() ?? DateTime.now())}.'),
          const SizedBox(height: 8),
          TextField(
            controller: qtyCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
                labelText: 'Cantidad a desechar (${batch.unit})'),
          ),
          const SizedBox(height: 4),
          Text(
              'Se descontará del stock actual. Restante en el lote: '
              '${_fmtQty(batch.remaining)} ${batch.unit}'),
        ],
      ),
      actionsBuilder: (ctx) => [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Desechar'),
        ),
      ],
    );
    if (confirmed != true || !context.mounted) return;
    final qty = double.tryParse(qtyCtrl.text) ?? 0;
    if (qty <= 0) return;
    final repo = await ref.read(repositoryProvider.future);
    try {
      await repo.discardBatch(batch, qty);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Lote desechado: -${_fmtQty(qty)} ${batch.unit}')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = batchStatus(batch, now);
    final days = daysUntil(batch.expiresAt?.toDate(), now);
    final active = !batch.discarded;
    return Card(
      color: batch.discarded
          ? null
          : status == BatchStatus.expired
              ? Colors.red.shade50
              : status == BatchStatus.nearExpiry
                  ? Colors.orange.shade50
                  : null,
      child: ListTile(
        leading: Icon(batch.discarded ? Icons.delete : Icons.layers),
        title: Text(
            '${_fmtQty(batch.quantity)} ${batch.unit} — producido ${fmt.format(batch.producedAt?.toDate() ?? DateTime.now())}'),
        subtitle: Text(
            'Restante: ${_fmtQty(batch.remaining)} ${batch.unit}'
            '${batch.expiresAt != null ? ' • Caduca: ${fmt.format(batch.expiresAt!.toDate())}' : ''}'
            '${batch.discarded ? ' • Desechado' : ''}'),
        isThreeLine: false,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (batch.expiresAt != null && !batch.discarded)
              Text(expiryLabel(status, days),
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: expiryColor(status),
                      fontSize: 12)),
            if (active)
              IconButton(
                tooltip: 'Desechar',
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: () => _discard(context, ref),
              ),
          ],
        ),
      ),
    );
  }
}