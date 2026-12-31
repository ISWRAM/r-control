import 'package:flutter_test/flutter_test.dart';
import 'package:inpos/models/daily_availability.dart';
import 'package:inpos/util/daily_utils.dart';

DailyAvailability _entry(String date, String type, String id,
        {double available = 5, double remaining = 5}) =>
    DailyAvailability(
      id: DailyAvailability.buildId(date, type, id),
      dateKey: date,
      targetType: type,
      targetId: id,
      targetName: id,
      unit: 'pza',
      available: available,
      remaining: remaining,
    );

void main() {
  final now = DateTime(2025, 6, 10, 14, 30);

  test('claves de fecha local', () {
    expect(dateKeyOf(DateTime(2025, 6, 10)), '2025-06-10');
    expect(dateKeyOf(DateTime(2025, 1, 3)), '2025-01-03');
    expect(todayDateKey(now), '2025-06-10');
  });

  test('mapa de hoy y remainingFor', () {
    final entries = [
      _entry('2025-06-10', 'product', 'p1', remaining: 2),
      _entry('2025-06-10', 'material', 'm1', remaining: 5),
      _entry('2025-06-09', 'product', 'p1'),
    ];
    final map = todayAvailabilityMap(entries, now);
    expect(map['product:p1'], 2);
    expect(map['material:m1'], 5);
    expect(map.containsKey('product:p1'), isTrue);
    expect(remainingFor(entries, now, 'product', 'p1'), 2);
    expect(remainingFor(entries, now, 'product', 'nada'), isNull);
  });

  test('decisión de descuento: marcado hoy consume disponibilidad', () {
    final entries = [_entry('2025-06-10', 'product', 'p1')];
    expect(shouldConsumeAvailability(entries, now, 'product', 'p1'), isTrue);
    expect(shouldConsumeAvailability(entries, now, 'product', 'p2'), isFalse);
    expect(shouldConsumeAvailability(const [], now, 'product', 'p1'), isFalse);
  });

  test('consumeRemaining nunca baja de cero', () {
    expect(consumeRemaining(5, 3), 2);
    expect(consumeRemaining(5, 5), 0);
    expect(consumeRemaining(5, 9), 0);
  });

  test('guard del POS bloquea al alcanzar el límite', () {
    expect(canAddToCart(null, 10), isTrue); // sin límite
    expect(canAddToCart(5, 0), isTrue);
    expect(canAddToCart(5, 4), isTrue);
    expect(canAddToCart(5, 5), isFalse);
    expect(canAddToCart(0, 0), isFalse);
  });

  test('fechas anteriores ordenadas y filtradas', () {
    final entries = [
      _entry('2025-06-10', 'product', 'p1'),
      _entry('2025-06-08', 'product', 'p2'),
      _entry('2025-06-09', 'material', 'm1'),
      _entry('2025-05-01', 'product', 'p3'),
    ];
    final dates = recentDatesWithEntries(entries, now);
    expect(dates, ['2025-06-09', '2025-06-08', '2025-05-01']);
    expect(entriesForDate(entries, '2025-06-09').length, 1);
  });

  test('roundtrip local', () {
    final e = _entry('2025-06-10', 'material', 'm1', available: 8, remaining: 3);
    final back = DailyAvailability.fromLocalJson(e.toLocalJson());
    expect(back.id, e.id);
    expect(back.available, 8);
    expect(back.remaining, 3);
    expect(back.targetType, 'material');
  });

  test('id determinista', () {
    expect(DailyAvailability.buildId('2025-06-10', 'product', 'p1'),
        '2025-06-10__product__p1');
  });
}