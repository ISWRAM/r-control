import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/app_settings.dart';
import '../../printing/printer_config.dart';
import '../../printing/printer_transport.dart';
import '../../printing/ticket_print_builder.dart';
import '../../providers/providers.dart';

/// Config de impresora — equivalente a la sección de impresión en
/// SettingsScreen.kt. De momento soporta impresora de red (TCP:9100),
/// que funciona en Android e iOS sin plugins. BT SPP/BLE pendiente.
class PrinterSettingsScreen extends ConsumerStatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  ConsumerState<PrinterSettingsScreen> createState() =>
      _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends ConsumerState<PrinterSettingsScreen> {
  final _store = PrinterConfigStore();
  final _hostCtrl = TextEditingController();
  final _portCtrl = TextEditingController(text: '9100');
  int _paperWidth = 58;
  bool _printLogo = true;
  bool _loaded = false;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _store.load().then((c) {
      if (!mounted) return;
      setState(() {
        _hostCtrl.text = c.deviceAddress;
        _portCtrl.text = '${c.port}';
        _paperWidth = c.paperWidthMm;
        _printLogo = c.printLogo;
        _loaded = true;
      });
    });
  }

  PrinterConfig _current() => PrinterConfig(
        deviceAddress: _hostCtrl.text.trim(),
        deviceName: 'Impresora de red',
        paperWidthMm: _paperWidth,
        printLogo: _printLogo,
        transport: 'network',
        port: int.tryParse(_portCtrl.text) ?? 9100,
      );

  Future<void> _save() async {
    await _store.save(_current());
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Configuración guardada')));
    }
  }

  Future<void> _testPrint() async {
    final config = _current();
    if (!config.isConfigured) return;
    setState(() => _testing = true);
    try {
      await _store.save(config);
      final settings = ref.read(settingsProvider).value ?? const AppSettings();
      final bytes = TicketPrintBuilder.buildBytes(
        TicketPrintBuilder.buildSampleSale(settings),
        settings,
        config,
      );
      await NetworkPrinterTransport(config.deviceAddress, port: config.port)
          .send(bytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Ticket de prueba enviado')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error de impresión: $e')));
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Impresora')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Impresora de red (WiFi/LAN)',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 4),
                        const Text(
                          'Impresora térmica ESC/POS conectada a la misma red '
                          '(puerto 9100). Funciona en Android e iOS.',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _hostCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                              labelText: 'Dirección IP', hintText: '192.168.1.50'),
                        ),
                        TextField(
                          controller: _portCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Puerto'),
                        ),
                        const SizedBox(height: 12),
                        SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(value: 58, label: Text('58 mm')),
                            ButtonSegment(value: 80, label: Text('80 mm')),
                          ],
                          selected: {_paperWidth},
                          onSelectionChanged: (s) =>
                              setState(() => _paperWidth = s.first),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Imprimir logo'),
                          value: _printLogo,
                          onChanged: (v) => setState(() => _printLogo = v),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.bluetooth_disabled),
                    title: const Text('Bluetooth'),
                    subtitle: const Text('SPP (Android) y BLE (iOS): pendiente'),
                    enabled: false,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _testing ? null : _testPrint,
                        child: _testing
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Imprimir prueba'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _save,
                        child: const Text('Guardar'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

