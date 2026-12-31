import '../models/product.dart';
import '../models/sale.dart';

/// Una línea del itemsSummary parseada de vuelta a datos.
class SoldLine {
  final double quantity;
  final String name;
  final double total;
  const SoldLine({required this.quantity, required this.name, required this.total});
}

/// Port de SalesAnalytics.kt: lee el historial para producir cifras reales.
/// Sale guarda sus artículos como texto libre (itemsSummary), así que hay
/// que re-parsear las líneas y cruzarlas con el catálogo.
class SalesAnalytics {
  /// Ejemplo: `2x Refresco Cola 600ml @ $18.0 = $36.00`
  static final _soldLine = RegExp(
      r'(\d+(?:\.\d+)?)\s*x\s*(.+?)\s*@\s*.*?=\s*(?:\$)?(\d+(?:\.\d+)?)');

  /// Ejemplo: `DEVOLUCIÓN: Cambio de Aceite y Filtro x1.0`
  static final _refundLine =
      RegExp(r'DEVOLUCIÓN:\s*(.+?)\s*x\s*(\d+(?:\.\d+)?)');

  static SoldLine? parseSoldLine(String line) {
    final m = _soldLine.firstMatch(line);
    if (m != null) {
      final quantity = double.tryParse(m.group(1) ?? '');
      final name = (m.group(2) ?? '').trim();
      if (quantity == null || name.isEmpty) return null;
      return SoldLine(
          quantity: quantity,
          name: name,
          total: double.tryParse(m.group(3) ?? '') ?? 0.0);
    }
    // Formato legado sin @ ni = (ventas antiguas del port Flutter):
    // "1x Aguachile Negro $130.00"
    final legacy = _legacySoldLine.firstMatch(line.trim());
    if (legacy == null) return null;
    final qty = double.tryParse(legacy.group(1) ?? '');
    final name = (legacy.group(2) ?? '').trim();
    if (qty == null || name.isEmpty) return null;
    return SoldLine(
        quantity: qty,
        name: name,
        total: double.tryParse(legacy.group(3) ?? '') ?? 0.0);
  }

  static final _legacySoldLine =
      RegExp(r'^(\d+(?:\.\d+)?)\s*x\s+(.+?)\s+\$?(\d+(?:\.\d+)?)$');

  static SoldLine? parseRefundLine(String text) {
    final m = _refundLine.firstMatch(text);
    if (m == null) return null;
    final name = (m.group(1) ?? '').trim();
    final quantity = double.tryParse(m.group(2) ?? '');
    if (name.isEmpty || quantity == null) return null;
    return SoldLine(quantity: quantity, name: name, total: 0.0);
  }

  /// Ganancia real del período: (precio venta - precio costo) de lo vendido,
  /// menos lo devuelto.
  static double realizedProfit(List<Sale> sales, List<Product> products) {
    if (sales.isEmpty || products.isEmpty) return 0.0;
    final byName = {for (final p in products) p.name: p};

    double margin(String name, double quantity) {
      final product = byName[name];
      if (product == null) return 0.0;
      return (product.salePrice - product.costPrice) * quantity;
    }

    final sold = sales
        .where((s) => !s.isRefund)
        .fold(0.0, (acc, sale) =>
            acc +
            sale.itemsSummary
                .split('\n')
                .fold(0.0, (lineAcc, line) =>
                    lineAcc + (parseSoldLine(line)?.let((l) => margin(l.name, l.quantity)) ?? 0.0)));

    final refunded = sales.where((s) => s.isRefund).fold(
        0.0,
        (acc, r) =>
            acc +
            (parseRefundLine(r.itemsSummary)?.let(
                    (l) => margin(l.name, l.quantity)) ??
                0.0));

    return sold - refunded;
  }

  /// Cantidad y valor vendido por nombre de artículo (para el top de ventas).
  /// Devuelve nombre -> (cantidad, total).
  static Map<String, (double, double)> itemSalesStats(List<Sale> sales) {
    final stats = <String, (double, double)>{};
    for (final sale in sales.where((s) => !s.isRefund)) {
      for (final line in sale.itemsSummary.split('\n')) {
        final parsed = parseSoldLine(line);
        if (parsed == null) continue;
        final current = stats[parsed.name] ?? (0.0, 0.0);
        stats[parsed.name] =
            (current.$1 + parsed.quantity, current.$2 + parsed.total);
      }
    }
    return stats;
  }
}

extension<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
