import 'package:shared_preferences/shared_preferences.dart';

/// Port de PrinterConfig.kt — config de la impresora térmica emparejada.
/// Se guarda local porque el emparejamiento es por dispositivo.
///
/// [transport]: 'bt' (Bluetooth SPP/BLE) o 'network' (TCP:9100).
/// Para 'network', [deviceAddress] guarda el host/IP de la impresora.
class PrinterConfig {
  final String deviceAddress;
  final String deviceName;
  final int paperWidthMm;
  final bool printLogo;
  final String transport;
  final int port;

  const PrinterConfig({
    this.deviceAddress = '',
    this.deviceName = '',
    this.paperWidthMm = 58,
    this.printLogo = true,
    this.transport = 'bt',
    this.port = 9100,
  });

  bool get isConfigured => deviceAddress.isNotEmpty;

  /// Caracteres por línea con la fuente A de la impresora.
  int get charsPerLine => paperWidthMm >= 80 ? 48 : 32;

  /// Puntos imprimibles del cabezal.
  int get dotsWidth => paperWidthMm >= 80 ? 576 : 384;

  int get logoWidthDots => (dotsWidth * 0.55).round();

  PrinterConfig copyWith({
    String? deviceAddress,
    String? deviceName,
    int? paperWidthMm,
    bool? printLogo,
    String? transport,
    int? port,
  }) =>
      PrinterConfig(
        deviceAddress: deviceAddress ?? this.deviceAddress,
        deviceName: deviceName ?? this.deviceName,
        paperWidthMm: paperWidthMm ?? this.paperWidthMm,
        printLogo: printLogo ?? this.printLogo,
        transport: transport ?? this.transport,
        port: port ?? this.port,
      );
}

/// Port de PrinterConfigStore.kt — mismas keys que el original.
class PrinterConfigStore {
  static const _keyAddress = 'printer_address';
  static const _keyName = 'printer_name';
  static const _keyPaperWidth = 'paper_width_mm';
  static const _keyPrintLogo = 'print_logo';
  static const _keyTransport = 'printer_transport';
  static const _keyPort = 'printer_port';

  Future<PrinterConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    return PrinterConfig(
      deviceAddress: prefs.getString(_keyAddress) ?? '',
      deviceName: prefs.getString(_keyName) ?? '',
      paperWidthMm: prefs.getInt(_keyPaperWidth) ?? 58,
      printLogo: prefs.getBool(_keyPrintLogo) ?? true,
      transport: prefs.getString(_keyTransport) ?? 'bt',
      port: prefs.getInt(_keyPort) ?? 9100,
    );
  }

  Future<void> save(PrinterConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAddress, config.deviceAddress);
    await prefs.setString(_keyName, config.deviceName);
    await prefs.setInt(_keyPaperWidth, config.paperWidthMm);
    await prefs.setBool(_keyPrintLogo, config.printLogo);
    await prefs.setString(_keyTransport, config.transport);
    await prefs.setInt(_keyPort, config.port);
  }
}
