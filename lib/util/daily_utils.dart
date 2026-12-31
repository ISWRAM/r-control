import '../models/daily_availability.dart';

/// Clave de fecha local yyyy-MM-dd.
String dateKeyOf(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String todayDateKey([DateTime? now]) => dateKeyOf(now ?? DateTime.now());

String _mapKey(String targetType, String targetId) => '$targetType:$targetId';

/// Mapa `'targetType:targetId' -> remaining` para los registros de hoy.
Map<String, double> todayAvailabilityMap(
  List<DailyAvailability> entries,
  DateTime now,
) {
  final key = todayDateKey(now);
  return {
    for (final e in entries)
      if (e.dateKey == key) _mapKey(e.targetType, e.targetId): e.remaining,
  };
}

/// `remaining` de un artículo hoy; null si no hay registro del día.
double? remainingFor(
  List<DailyAvailability> entries,
  DateTime now,
  String targetType,
  String targetId,
) =>
    todayAvailabilityMap(entries, now)[_mapKey(targetType, targetId)];

/// Decisiones de descuento al vender: si hay registro del día para el
/// artículo, se consume SOLO la disponibilidad; si no, se descuenta stock.
bool shouldConsumeAvailability(
  List<DailyAvailability> entries,
  DateTime now,
  String targetType,
  String targetId,
) =>
    remainingFor(entries, now, targetType, targetId) != null;

/// Nuevo `remaining` tras consumir [quantity] (clamp ≥ 0).
double consumeRemaining(double current, double quantity) =>
    (current - quantity).clamp(0.0, double.infinity);

/// Guard del POS: se permite agregar si no hay límite del día o si la
/// cantidad en carrito aún no alcanza el `remaining`.
bool canAddToCart(double? remaining, double inCart) =>
    remaining == null || inCart < remaining;

/// Fechas anteriores (descendente) que tienen registros, para la opción
/// "generar a partir de días anteriores".
List<String> recentDatesWithEntries(
  List<DailyAvailability> entries,
  DateTime now, {
  int limit = 30,
}) {
  final today = todayDateKey(now);
  final keys = entries.map((e) => e.dateKey).where((k) => k != today).toSet();
  final sorted = keys.toList()..sort((a, b) => b.compareTo(a));
  return sorted.take(limit).toList();
}

/// Devuelve los registros de una fecha como base para copiar.
List<DailyAvailability> entriesForDate(
  List<DailyAvailability> entries,
  String dateKey,
) =>
    entries.where((e) => e.dateKey == dateKey).toList();