import 'dart:typed_data';

import '../models/app_settings.dart';
import '../models/sale.dart';
import '../util/ticket_formatter.dart';
import 'esc_pos_builder.dart';
import 'printer_config.dart';

/// Port de TicketPrintBuilder.kt: Sale + Settings -> bytes ESC/POS.
class TicketPrintBuilder {
  static Uint8List buildBytes(Sale sale, AppSettings settings, PrinterConfig config) {
    final builder = EscPosBuilder().init();

    if (config.printLogo && settings.logoBase64.isNotEmpty) {
      final logo = decodeLogoBase64(settings.logoBase64);
      if (logo != null) {
        builder.alignCenter().raster(logo, config.logoWidthDots).line();
      }
    }

    for (final line in TicketFormatter.buildLines(sale, settings,
        charsPerLine: config.charsPerLine)) {
      switch (line.align) {
        case TicketAlign.left:
          builder.alignLeft();
        case TicketAlign.center:
          builder.alignCenter();
        case TicketAlign.right:
          builder.alignRight();
      }
      builder.bold(line.bold);
      if (line.doubleSize) {
        builder.doubleSize(true).line(line.text).doubleSize(false);
      } else {
        builder.line(line.text);
      }
    }

    builder.bold(false);
    builder.cut();
    return builder.build();
  }

  /// Ticket de muestra para "imprimir prueba" en ajustes.
  static Sale buildSampleSale(AppSettings settings) {
    final symbol = settings.currencySymbol;
    return Sale(
      invoiceNumber: 'PRUEBA',
      clientName: 'Cliente de Prueba',
      clientTaxId: 'XAXX010101000',
      itemsSummary: '1x Ticket de prueba @ ${symbol}10.00 = ${symbol}10.00',
      subtotal: 10.0,
      tax: 0.0,
      total: 10.0,
      paymentMethod: 'EFECTIVO',
      amountPaid: 10.0,
      changeAmount: 0.0,
      isInvoice: false,
    );
  }
}
