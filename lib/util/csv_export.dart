import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/client.dart';
import '../models/product.dart';
import '../models/sale.dart';

/// Port de CsvExportUtils: genera CSVs y los comparte por el share sheet.
class CsvExport {
  static String _esc(String v) =>
      v.contains(',') || v.contains('"') || v.contains('\n')
          ? '"${v.replaceAll('"', '""')}"'
          : v;

  static String productsToCsv(List<Product> products) {
    final rows = StringBuffer('id,nombre,codigo,categoria,costo,precio,stock,minStock,unidad,proveedor\n');
    for (final p in products) {
      rows.writeln([
        p.id, _esc(p.name), p.barcode, _esc(p.category),
        p.costPrice, p.salePrice, p.currentStock, p.minStock,
        _esc(p.unit), p.supplierId,
      ].join(','));
    }
    return rows.toString();
  }

  static String servicesToCsv(List<Product> services) {
    final rows = StringBuffer('id,nombre,categoria,costo,precio,duracion,garantia\n');
    for (final s in services) {
      rows.writeln([
        s.id, _esc(s.name), _esc(s.category), s.costPrice, s.salePrice,
        _esc(s.estimatedDuration), _esc(s.warrantyText),
      ].join(','));
    }
    return rows.toString();
  }

  static String clientsToCsv(List<Client> clients) {
    final rows =
        StringBuffer('id,nombre,rfc,telefono,email,direccion,limiteCredito,saldo\n');
    for (final c in clients) {
      rows.writeln([
        c.id, _esc(c.name), c.taxId, c.phone, c.email,
        _esc(c.address), c.creditBalance,
      ].join(','));
    }
    return rows.toString();
  }

  static String salesToCsv(List<Sale> sales, String currencySymbol) {
    final rows = StringBuffer(
        'id,folio,fecha,tipo,cliente,articulos,total,metodoPago,devuelto\n');
    for (final s in sales) {
      rows.writeln([
        s.id,
        s.invoiceNumber,
        s.createdAt?.toDate().toIso8601String() ?? '',
        s.isInvoice ? 'FACTURA' : 'TICKET',
        _esc(s.clientName),
        _esc(s.itemsSummary),
        '$currencySymbol${s.total.toStringAsFixed(2)}',
        s.paymentMethod,
        s.isRefund ? 'SI' : 'NO',
      ].join(','));
    }
    return rows.toString();
  }

  static Future<void> share(String fileName, String csv) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(csv);
    await SharePlus.instance
        .share(ShareParams(files: [XFile(file.path)], subject: fileName));
  }
}
