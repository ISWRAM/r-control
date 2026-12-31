import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inpos/models/production_batch.dart';
import 'package:inpos/util/production_utils.dart';

ProductionBatch _batch({DateTime? expiresAt, double remaining = 10, bool discarded = false}) =>
    ProductionBatch(
      id: 'b1',
      targetType: 'material',
      targetId: 'm1',
      targetName: 'Salsa',
      quantity: 10,
      remaining: remaining,
      unit: 'ml',
      producedAt: Timestamp.fromDate(DateTime(2025, 1, 1)),
      expiresAt: expiresAt != null ? Timestamp.fromDate(expiresAt) : null,
      discarded: discarded,
    );

void main() {
  final now = DateTime(2025, 6, 10, 15, 30);

  test('daysUntil calcula días restantes', () {
    expect(daysUntil(DateTime(2025, 6, 12), now), 2);
    expect(daysUntil(DateTime(2025, 6, 10), now), 0);
    expect(daysUntil(DateTime(2025, 6, 9), now), -1);
    expect(daysUntil(null, now), 0);
  });

  test('estado del lote según caducidad', () {
    expect(batchStatus(_batch(expiresAt: DateTime(2025, 6, 20)), now),
        BatchStatus.fresh);
    expect(batchStatus(_batch(expiresAt: DateTime(2025, 6, 11)), now),
        BatchStatus.nearExpiry);
    expect(batchStatus(_batch(expiresAt: DateTime(2025, 6, 10)), now),
        BatchStatus.nearExpiry); // vence hoy
    expect(batchStatus(_batch(expiresAt: DateTime(2025, 6, 9)), now),
        BatchStatus.expired);
    expect(batchStatus(_batch(expiresAt: DateTime(2025, 6, 20), discarded: true), now),
        BatchStatus.discarded);
  });

  test('etiquetas de leyenda', () {
    expect(expiryLabel(BatchStatus.expired, -1), 'Vencido');
    expect(expiryLabel(BatchStatus.nearExpiry, 0), 'Vence hoy');
    expect(expiryLabel(BatchStatus.nearExpiry, 1), 'Vence en 1 d');
    expect(expiryLabel(BatchStatus.fresh, 5), 'Vence en 5 d');
    expect(expiryLabel(BatchStatus.discarded, 0), 'Desechado');
  });

  test('leyenda activa elige el lote más próximo a vencer', () {
    final batches = [
      _batch(expiresAt: DateTime(2025, 6, 20)),
      _batch(expiresAt: DateTime(2025, 6, 11)),
    ];
    final legend = activeExpiryLegend(batches, 'm1', now);
    expect(legend, isNotNull);
    expect(legend!.label, 'Vence en 1 d');
    // Vencidos o desechados no aparecen en la leyenda activa.
    final other = [
      _batch(expiresAt: DateTime(2025, 6, 9)),
      _batch(expiresAt: DateTime(2025, 6, 20), discarded: true),
    ];
    expect(activeExpiryLegend(other, 'm1', now), isNull);
  });

  test('roundtrip local del lote', () {
    final b = _batch(expiresAt: DateTime(2025, 6, 20));
    final back = ProductionBatch.fromLocalJson(b.toLocalJson());
    expect(back.targetId, 'm1');
    expect(back.remaining, 10);
    expect(back.expiresAt, isNotNull);
    expect(back.discarded, isFalse);
  });
}