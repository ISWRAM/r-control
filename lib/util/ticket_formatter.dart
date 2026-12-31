import 'package:intl/intl.dart';

import '../models/app_settings.dart';
import '../models/sale.dart';

enum TicketAlign { left, center, right }

class TicketLine {
  final String text;
  final TicketAlign align;
  final bool bold;
  final bool doubleSize;

  const TicketLine(this.text, {this.align = TicketAlign.left, this.bold = false, this.doubleSize = false});
}

/// Fuente única del contenido del ticket: las mismas líneas alimentan la
/// impresora ESC/POS, el "compartir como texto" y el PDF. Port de TicketFormatter.kt.
class TicketFormatter {
  static List<TicketLine> buildLines(
    Sale sale,
    AppSettings settings, {
    int charsPerLine = 32,
  }) {
    final chars = charsPerLine < 20 ? 20 : charsPerLine;
    final lines = <TicketLine>[];
    final isMexico = settings.countryFiscalRegime != 'USA';
    String money(num value) => '${settings.currencySymbol}${value.toStringAsFixed(2)}';

    final date = sale.createdAt?.toDate() ?? DateTime.now();
    final fullDate = DateFormat('dd/MM/yyyy HH:mm').format(date);
    final shortDate = DateFormat('dd/MM/yy HH:mm').format(date);

    // ---- Encabezado del comercio ----
    // Doble tamaño imprime dos veces más ancho: solo se usa si el nombre cabe
    // en media línea; nombres largos se envuelven en vez de desbordar.
    final businessName = settings.businessName.toUpperCase();
    final nameDoubleSize = businessName.length * 2 <= chars;
    final nameWrapWidth = nameDoubleSize ? chars ~/ 2 : chars;
    for (final part in _wrap(businessName, nameWrapWidth)) {
      lines.add(TicketLine(part, align: TicketAlign.center, bold: true, doubleSize: nameDoubleSize));
    }
    if (settings.businessTaxId.isNotEmpty || settings.postalCode.isNotEmpty) {
      final taxLine = isMexico
          ? 'RFC: ${settings.businessTaxId}  C.P. ${settings.postalCode}'
          : 'EIN: ${settings.businessTaxId}  ZIP ${settings.postalCode}';
      for (final part in _wrap(taxLine, chars)) {
        lines.add(TicketLine(part, align: TicketAlign.center));
      }
    }
    if (settings.businessAddress.isNotEmpty) {
      for (final part in _wrap(settings.businessAddress, chars)) {
        lines.add(TicketLine(part, align: TicketAlign.center));
      }
    }
    if (settings.businessPhone.isNotEmpty) {
      for (final part in _wrap('Tel: ${settings.businessPhone}', chars)) {
        lines.add(TicketLine(part, align: TicketAlign.center));
      }
    }

    // ---- Folio / cliente ----
    lines.add(TicketLine(separator(chars)));
    final folioLabel = 'FOLIO: ${sale.invoiceNumber}';
    final folioDate = folioLabel.length + 1 + fullDate.length <= chars ? fullDate : shortDate;
    lines.addAll(_twoColumnLines(folioLabel, folioDate, chars));
    if (sale.clientName.isNotEmpty) {
      lines.addAll(_twoColumnLines('CLIENTE:', sale.clientName, chars));
    }
    if (sale.clientTaxId.isNotEmpty) {
      final label = isMexico ? 'RFC RECEPTOR:' : 'TAX ID:';
      lines.addAll(_twoColumnLines(label, sale.clientTaxId, chars));
    }

    // ---- Artículos ----
    lines.add(TicketLine(separator(chars)));
    for (final item in sale.itemsSummary.split('\n').where((l) => l.trim().isNotEmpty)) {
      for (final part in _wrap(item, chars)) {
        lines.add(TicketLine(part));
      }
    }
    lines.add(TicketLine(separator(chars)));

    // ---- Totales ----
    if (sale.isInvoice && sale.subtotal > 0) {
      lines.addAll(_twoColumnLines('Subtotal:', money(sale.subtotal), chars));
      lines.addAll(_twoColumnLines('IVA (${settings.taxRate}%):', money(sale.tax), chars));
    }
    lines.addAll(_twoColumnLines(
      sale.isRefund ? 'TOTAL DEVUELTO:' : 'TOTAL:',
      money(sale.total),
      chars,
      bold: true,
    ));
    lines.addAll(_twoColumnLines('Método de pago:', sale.paymentMethod, chars));
    if (sale.amountPaid > 0) {
      lines.addAll(_twoColumnLines('Pagó con:', money(sale.amountPaid), chars));
      lines.addAll(_twoColumnLines('Cambio:', money(sale.changeAmount), chars));
    }
    if (sale.refundReason.isNotEmpty) {
      lines.addAll(_twoColumnLines('Motivo:', sale.refundReason, chars));
    }

    // ---- Pie ----
    lines.add(const TicketLine(''));
    if (settings.ticketHeader.isNotEmpty) {
      for (final part in _wrap(settings.ticketHeader, chars)) {
        lines.add(TicketLine(part, align: TicketAlign.center));
      }
    }
    if (settings.ticketFooter.isNotEmpty) {
      for (final part in _wrap(settings.ticketFooter, chars)) {
        lines.add(TicketLine(part, align: TicketAlign.center));
      }
    }
    final legalText = isMexico
        ? 'Comprobante simplificado conforme a CFF y LFPDPPP.'
        : 'Retail sales receipt. Compliant with US Sales Tax and CCPA.';
    for (final part in _wrap(legalText, chars)) {
      lines.add(TicketLine(part, align: TicketAlign.center));
    }

    return lines;
  }

  static String buildPlainText(Sale sale, AppSettings settings, {int charsPerLine = 32}) =>
      buildLines(sale, settings, charsPerLine: charsPerLine).map((l) => l.text).join('\n');

  static String separator(int chars) => '-' * chars;

  /// Fila etiqueta/valor. Si el valor no cabe junto a la etiqueta se envuelve
  /// en las líneas siguientes para no desbordar el ancho del papel.
  static List<TicketLine> _twoColumnLines(
    String label,
    String value,
    int chars, {
    bool bold = false,
  }) {
    final single = _twoColumn(label, value, chars);
    if (single.length <= chars) return [TicketLine(single, bold: bold)];
    return [
      TicketLine(label, bold: bold),
      ..._wrap(value, chars).map((p) => TicketLine(p, bold: bold)),
    ];
  }

  static String _twoColumn(String left, String right, int chars) {
    final padding = chars - left.length - right.length;
    return padding >= 1 ? left + ' ' * padding + right : '$left $right';
  }

  static List<String> _wrap(String text, int chars) {
    if (text.length <= chars) return [text];
    final result = <String>[];
    var remaining = text;
    while (remaining.length > chars) {
      var cut = remaining.lastIndexOf(' ', chars);
      if (cut <= 0) cut = chars;
      result.add(remaining.substring(0, cut).trimRight());
      remaining = remaining.substring(cut).trimLeft();
    }
    if (remaining.isNotEmpty) result.add(remaining);
    return result;
  }
}
