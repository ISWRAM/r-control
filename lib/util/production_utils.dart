import 'package:material_ui/material_ui.dart';

import '../models/production_batch.dart';

/// Estado de vida de un lote de producción.
enum BatchStatus { fresh, nearExpiry, expired, discarded }

/// Días hasta [expiresAt]: 0 = vence hoy, negativo = ya venció.
int daysUntil(DateTime? expiresAt, DateTime now) {
  if (expiresAt == null) return 0;
  final expiry = DateTime(expiresAt.year, expiresAt.month, expiresAt.day);
  final today = DateTime(now.year, now.month, now.day);
  return expiry.difference(today).inDays;
}

/// Días de anticipación con los que se marca un lote como "por vencer".
const int nearExpiryThresholdDays = 1;

BatchStatus batchStatus(ProductionBatch batch, DateTime now) {
  if (batch.discarded) return BatchStatus.discarded;
  final days = daysUntil(batch.expiresAt?.toDate(), now);
  if (days < 0) return BatchStatus.expired;
  if (days <= nearExpiryThresholdDays) return BatchStatus.nearExpiry;
  return BatchStatus.fresh;
}

/// Etiqueta legible para la UI.
String expiryLabel(BatchStatus status, int days) => switch (status) {
      BatchStatus.discarded => 'Desechado',
      BatchStatus.expired => 'Vencido',
      BatchStatus.nearExpiry => days == 0 ? 'Vence hoy' : 'Vence en $days d',
      BatchStatus.fresh => days > 0 ? 'Vence en $days d' : 'Sin caducidad',
    };

/// Color de la leyenda (verde / ámbar / rojo / gris).
Color expiryColor(BatchStatus status) => switch (status) {
      BatchStatus.fresh => Colors.green.shade700,
      BatchStatus.nearExpiry => Colors.orange.shade800,
      BatchStatus.expired => Colors.red.shade700,
      BatchStatus.discarded => Colors.grey.shade500,
    };

/// Leyenda del lote activo más próximo a vencer de un objetivo
/// (material o producto). Devuelve null si no hay lotes con caducidad.
({String label, Color color})? activeExpiryLegend(
  List<ProductionBatch> batches,
  String targetId,
  DateTime now,
) {
  final active = batches
      .where((b) =>
          b.targetId == targetId &&
          !b.discarded &&
          b.expiresAt != null &&
          !b.expiresAt!.toDate().isBefore(now))
      .toList();
  if (active.isEmpty) return null;
  active.sort((a, b) => a.expiresAt!.compareTo(b.expiresAt!));
  final nearest = active.first;
  final status = batchStatus(nearest, now);
  return (
    label: expiryLabel(status, daysUntil(nearest.expiresAt?.toDate(), now)),
    color: expiryColor(status),
  );
}