import 'dart:io';
import 'dart:typed_data';

/// Transporte de impresión. Los bytes ESC/POS son agnósticos al medio:
/// el mismo ticket sale por WiFi (TCP:9100), BLE o SPP.
abstract class PrinterTransport {
  /// Envía el byte stream a la impresora configurada.
  /// Lanza excepción con mensaje legible si falla.
  Future<void> send(Uint8List bytes);
}

/// Impresora de red ESC/POS (WiFi/Ethernet) — funciona en Android, iOS y
/// escritorio sin plugins: socket TCP crudo al puerto 9100.
class NetworkPrinterTransport implements PrinterTransport {
  final String host;
  final int port;
  final Duration timeout;

  const NetworkPrinterTransport(this.host, {this.port = 9100, this.timeout = const Duration(seconds: 5)});

  @override
  Future<void> send(Uint8List bytes) async {
    final socket = await Socket.connect(host, port, timeout: timeout);
    try {
      socket.add(bytes);
      await socket.flush();
      // Pequeña espera para que el último comando (corte) llegue antes de cerrar.
      await Future.delayed(const Duration(milliseconds: 300));
    } finally {
      await socket.close();
    }
  }
}
