import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../models/app_settings.dart';
import '../../models/sale.dart';
import '../../printing/printer_config.dart';
import '../../printing/printer_transport.dart';
import '../../printing/ticket_print_builder.dart';
import '../../util/app_sheet.dart';
import '../../util/logo_utils.dart';
import '../../util/ticket_formatter.dart';

/// Port de TicketReceiptDialog.kt: vista previa del ticket estilo térmico +
/// acciones Imprimir / Compartir (texto, PDF, imagen) / Devolver / Listo.
///
/// [onRequestReturn] es opcional: si se pasa y la venta no es devolución,
/// aparece el botón "Registrar devolución".
Future<void> showTicketReceiptDialog(
  BuildContext context,
  Sale sale,
  AppSettings settings, {
  VoidCallback? onRequestReturn,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.9),
        child: _TicketReceiptDialog(
            sale: sale, settings: settings, onRequestReturn: onRequestReturn),
      ),
    ),
  );
}

class _TicketReceiptDialog extends StatefulWidget {
  const _TicketReceiptDialog(
      {required this.sale, required this.settings, this.onRequestReturn});

  final Sale sale;
  final AppSettings settings;
  final VoidCallback? onRequestReturn;

  @override
  State<_TicketReceiptDialog> createState() => _TicketReceiptDialogState();
}

class _TicketReceiptDialogState extends State<_TicketReceiptDialog> {
  final _captureKey = GlobalKey();
  bool _printing = false;

  Future<void> _printTicket() async {
    final config = await PrinterConfigStore().load();
    if (!mounted) return;
    if (!config.isConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Configura la impresora en Ajustes → Impresora')));
      return;
    }
    if (config.transport != 'network') {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Impresión Bluetooth pendiente; usa transporte de red (WiFi)')));
      return;
    }
    setState(() => _printing = true);
    try {
      final bytes =
          TicketPrintBuilder.buildBytes(widget.sale, widget.settings, config);
      await NetworkPrinterTransport(config.deviceAddress, port: config.port)
          .send(bytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Ticket enviado a la impresora')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error al imprimir: $e')));
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  void _shareText() {
    SharePlus.instance.share(ShareParams(
      text: TicketFormatter.buildPlainText(widget.sale, widget.settings),
      subject: 'Ticket ${widget.sale.invoiceNumber}',
    ));
  }

  /// Captura el widget del ticket como PNG (equivalente a shareAsImage).
  Future<void> _shareImage() async {
    try {
      final boundary = _captureKey.currentContext!.findRenderObject()
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final png = byteData!.buffer.asUint8List();
      final dir = await getTemporaryDirectory();
      final file =
          File('${dir.path}/ticket_${widget.sale.invoiceNumber}.png');
      await file.writeAsBytes(png);
      await SharePlus.instance.share(ShareParams(
          files: [XFile(file.path)],
          subject: 'Ticket ${widget.sale.invoiceNumber}'));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error al generar imagen: $e')));
      }
    }
  }

  /// PDF simple del ticket (Courier = WinAnsi, cubre acentos en español).
  Future<void> _sharePdf() async {
    try {
      final doc = pw.Document();
      final text =
          TicketFormatter.buildPlainText(widget.sale, widget.settings);
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.roll80,
        build: (ctx) => pw.Text(text,
            style: pw.TextStyle(font: pw.Font.courier(), fontSize: 9)),
      ));
      final dir = await getTemporaryDirectory();
      final file =
          File('${dir.path}/ticket_${widget.sale.invoiceNumber}.pdf');
      await file.writeAsBytes(await doc.save());
      await SharePlus.instance.share(ShareParams(
          files: [XFile(file.path)],
          subject: 'Ticket ${widget.sale.invoiceNumber}'));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error al generar PDF: $e')));
      }
    }
  }

  void _showShareOptions() {
    showAppSheet(
      context: context,
      title: 'Compartir ticket',
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Elige el formato para enviar el ticket ${widget.sale.invoiceNumber}.',
              style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 12),
          _shareOption(ctx, Icons.chat, 'Texto plano (WhatsApp)', _shareText),
          const SizedBox(height: 8),
          _shareOption(ctx, Icons.picture_as_pdf, 'Documento PDF', _sharePdf),
          const SizedBox(height: 8),
          _shareOption(ctx, Icons.image, 'Imagen (PNG)', _shareImage),
        ],
      ),
      actionsBuilder: (ctx) => [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }

  Widget _shareOption(
          BuildContext ctx, IconData icon, String label, FutureOr Function() action) =>
      OutlinedButton.icon(
        icon: Icon(icon, size: 18),
        label: Text(label),
        onPressed: () {
          Navigator.pop(ctx);
          action();
        },
      );

  @override
  Widget build(BuildContext context) {
    final sale = widget.sale;
    final settings = widget.settings;
    final isMexico = settings.countryFiscalRegime != 'USA';
    final cur = settings.currencySymbol;
    final dateStr = DateFormat('dd/MM/yyyy HH:mm')
        .format(sale.createdAt?.toDate() ?? DateTime.now());
    final logoBytes = LogoUtils.decodeBase64(settings.logoBase64);
    final title = sale.isRefund
        ? 'COMPROBANTE DEVOLUCIÓN'
        : sale.isInvoice
            ? 'FACTURA ELECTRÓNICA'
            : 'TICKET DE VENTA';
    final titleColor =
        sale.isRefund ? Theme.of(context).colorScheme.error : Theme.of(context).colorScheme.primary;

    return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // --- Encabezado del diálogo ---
            Row(
              children: [
                Icon(
                  sale.isRefund ? Icons.receipt : Icons.check_circle,
                  color: titleColor,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title,
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: titleColor)),
                ),
                IconButton(
                  key: const Key('close_ticket_button'),
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // --- Vista previa estilo ticket térmico (capturable a PNG) ---
            RepaintBoundary(
              key: _captureKey,
              child: Container(
                width: 320,
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFAFA),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (logoBytes != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Image.memory(logoBytes,
                            height: 68, fit: BoxFit.contain),
                      ),
                    Text(settings.businessName.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 17,
                            color: Color(0xFF0F172A))),
                    if (settings.businessTaxId.isNotEmpty ||
                        settings.postalCode.isNotEmpty)
                      Text(
                        isMexico
                            ? 'RFC EMISOR: ${settings.businessTaxId} • C.P. ${settings.postalCode}'
                            : 'EIN / TAX ID: ${settings.businessTaxId} • ZIP ${settings.postalCode}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF475569),
                            fontWeight: FontWeight.w500),
                      ),
                    if (settings.businessAddress.isNotEmpty)
                      Text(settings.businessAddress,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFF475569))),
                    if (settings.businessPhone.isNotEmpty)
                      Text('Tel: ${settings.businessPhone}',
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFF475569))),
                    const _Sep(),
                    _row('FOLIO: ${sale.invoiceNumber}', dateStr,
                        leftBold: true),
                    if (sale.clientName.isNotEmpty)
                      _row('CLIENTE:', sale.clientName, leftBold: true),
                    if (sale.clientTaxId.isNotEmpty)
                      _row(isMexico ? 'RFC RECEPTOR:' : 'TAX ID CLIENTE:',
                          sale.clientTaxId,
                          leftBold: true),
                    const _Sep(),
                    for (final line in sale.itemsSummary
                        .split('\n')
                        .where((l) => l.trim().isNotEmpty))
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(line,
                              style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12,
                                  color: Color(0xFF1E293B))),
                        ),
                      ),
                    const _Sep(),
                    if (sale.isInvoice && sale.subtotal > 0) ...[
                      _row('Subtotal:',
                          '$cur${sale.subtotal.toStringAsFixed(2)}'),
                      _row('IVA (${settings.taxRate}%):',
                          '$cur${sale.tax.toStringAsFixed(2)}'),
                    ],
                    _row(
                      sale.isRefund ? 'TOTAL DEVUELTO:' : 'TOTAL:',
                      '$cur${sale.total.toStringAsFixed(2)}',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: sale.isRefund
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF0F172A)),
                    ),
                    _row('Método de pago:', sale.paymentMethod),
                    if (sale.cardLast4.isNotEmpty)
                      _row('Tarjeta:', '•••• ${sale.cardLast4}'),
                    if (sale.transferFolio.isNotEmpty)
                      _row('Folio seguimiento:', sale.transferFolio),
                    if (sale.amountPaid > 0) ...[
                      _row('Pagó con:',
                          '$cur${sale.amountPaid.toStringAsFixed(2)}'),
                      _row('Cambio:',
                          '$cur${sale.changeAmount.toStringAsFixed(2)}'),
                    ],
                    if (sale.refundReason.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Motivo devolución: ${sale.refundReason}',
                          style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFFB91C1C),
                              fontStyle: FontStyle.italic),
                        ),
                      ),
                    const SizedBox(height: 12),
                    if (settings.ticketHeader.isNotEmpty)
                      Text(settings.ticketHeader,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF334155),
                              fontWeight: FontWeight.w500)),
                    if (settings.ticketFooter.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(settings.ticketFooter,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 10, color: Color(0xFF64748B))),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      isMexico
                          ? 'Comprobante Fiscal Digital simplificado conforme a CFF y LFPDPPP.'
                          : 'Retail sales receipt. Compliant with US Sales Tax and CCPA privacy standards.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 9, color: Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // --- Acciones etiquetadas ---
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('print_ticket_button'),
                    icon: _printing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.print, size: 18),
                    label: const Text('Imprimir', maxLines: 1),
                    onPressed: _printing ? null : _printTicket,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('share_ticket_button'),
                    style: OutlinedButton.styleFrom(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 8)),
                    icon: const Icon(Icons.share, size: 18),
                    label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Compartir')),
                    onPressed: _showShareOptions,
                  ),
                ),
              ],
            ),
            if (widget.onRequestReturn != null && !sale.isRefund) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('return_ticket_button'),
                style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                    minimumSize: const Size.fromHeight(40)),
                icon: const Icon(Icons.assignment_return, size: 18),
                label: const Text('Registrar devolución'),
                onPressed: () {
                  Navigator.pop(context);
                  widget.onRequestReturn!();
                },
              ),
            ],
            const SizedBox(height: 4),
            TextButton(
              key: const Key('dismiss_ticket_button'),
              style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(36)),
              onPressed: () => Navigator.pop(context),
              child: const Text('Listo'),
            ),
          ],
        ),
    );
  }

  Widget _row(String left, String right,
          {bool leftBold = false, TextStyle? style}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(left,
                  style: style ??
                      TextStyle(
                          fontSize: 11,
                          fontWeight:
                              leftBold ? FontWeight.w600 : FontWeight.normal,
                          color: const Color(0xFF64748B))),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(right,
                  textAlign: TextAlign.right,
                  style: style ?? const TextStyle(fontSize: 11)),
            ),
          ],
        ),
      );
}

class _Sep extends StatelessWidget {
  const _Sep();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 6),
        child: Text('- - - - - - - - - - - - - - - - - -',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: Color(0xFF94A3B8))),
      );
}
