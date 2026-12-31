import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/firestore_inventory_repository.dart';
import '../../data/local_inventory_repository.dart';
import '../../providers/providers.dart';
import '../../util/app_sheet.dart';
import '../../util/csv_export.dart';
import '../../util/demo_data.dart';
import '../auth/google_auth.dart';
import 'business_settings_screen.dart';
import 'legal_center_screen.dart';
import 'printer_settings_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final session = ref.read(sessionProvider);
    if (session is GoogleSession) {
      await FirebaseAuth.instance.signOut();
    } else if (session is LocalSession) {
      await ref.read(localAccountProvider.notifier).clear();
    }
  }

  Future<void> _exportCsv(BuildContext context, WidgetRef ref,
      String label, Future<String> Function(dynamic repo) buildCsv,
      String fileName) async {
    try {
      final repo = await ref.read(repositoryProvider.future);
      await CsvExport.share(fileName, await buildCsv(repo));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error al exportar $label: $e')));
      }
    }
  }

  Future<void> _clearCollection(
    BuildContext context,
    WidgetRef ref,
    String label,
    Future<void> Function(dynamic repo) action,
  ) async {
    final ok = await showAppSheet<bool>(
      context: context,
      title: 'Confirmar borrado',
      builder: (ctx) => Text('Se eliminarán todos los $label. ¿Continuar?'),
      actionsBuilder: (ctx) => [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Borrar')),
      ],
    );
    if (ok != true || !context.mounted) return;
    final repo = await ref.read(repositoryProvider.future);
    try {
      await action(repo);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$label eliminados')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _seedDemo(BuildContext context, WidgetRef ref) async {
    final ok = await showAppSheet<bool>(
      context: context,
      title: 'Catálogo de demostración',
      builder: (ctx) => const Text(
          'Se agregarán productos de muestra con códigos comerciales, '
          'proveedores y un cliente frecuente para probar el POS.'),
      actionsBuilder: (ctx) => [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cargar')),
      ],
    );
    if (ok != true || !context.mounted) return;
    try {
      final repo = await ref.read(repositoryProvider.future);
      await seedSampleData(repo);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Catálogo de demostración cargado')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
    final repo = await ref.read(repositoryProvider.future);
    if (repo is! LocalInventoryRepository) return;
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/respaldo_invenstock.json');
      await file.writeAsString(await repo.exportBackupJson());
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path)],
        subject: 'Respaldo InPos',
      ));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error al exportar: $e')));
      }
    }
  }

  Future<void> _importBackup(BuildContext context, WidgetRef ref) async {
    final repo = await ref.read(repositoryProvider.future);
    if (repo is! LocalInventoryRepository) return;
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (files.isEmpty || !context.mounted) return;
    // Confirmación: restaurar reemplaza los datos actuales del dispositivo.
    final ok = await showAppSheet<bool>(
      context: context,
      title: 'Restaurar respaldo',
      builder: (ctx) => const Text(
          'Se reemplazarán los datos actuales (productos, clientes, ventas '
          'y configuración) con el contenido del archivo seleccionado. '
          '¿Continuar?'),
      actionsBuilder: (ctx) => [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restaurar')),
      ],
    );
    if (ok != true || !context.mounted) return;
    try {
      final bytes = await files.first.readAsBytes();
      await repo.importBackupJson(utf8.decode(bytes));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Respaldo restaurado')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Respaldo inválido: $e')));
      }
    }
  }

  /// Migra la cuenta local a la nube: sign-in Google + copia de todas las
  /// colecciones preservando IDs (no toca stock ni folios).
  Future<void> _migrateToCloud(BuildContext context, WidgetRef ref) async {
    final ok = await showAppSheet<bool>(
      context: context,
      title: 'Subir a la nube',
      builder: (ctx) => const Text(
          'Se iniciará sesión con Google y se copiarán todos los datos '
          'locales a tu cuenta. Los datos seguirán también en este dispositivo.'),
      actionsBuilder: (ctx) => [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Continuar')),
      ],
    );
    if (ok != true || !context.mounted) return;
    final repo = await ref.read(repositoryProvider.future);
    if (repo is! LocalInventoryRepository || !context.mounted) return;

    try {
      await signInWithGoogle();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error al iniciar sesión: $e')));
      }
      return;
    }
    if (!context.mounted) return;

    try {
      final cloud = FirestoreInventoryRepository();
      await cloud.importAll(
        products: await repo.observeProducts().first,
        clients: await repo.observeClients().first,
        suppliers: await repo.observeSuppliers().first,
        purchaseOrders: await repo.observePurchaseOrders().first,
        sales: await repo.observeSales().first,
        expenses: await repo.observeExpenses().first,
        rawMaterials: await repo.observeRawMaterials().first,
        productionBatches: await repo.observeProductionBatches().first,
        dailyAvailability: await repo.observeDailyAvailability().first,
        settings: await repo.observeSettings().first,
      );
      await ref.read(localAccountProvider.notifier).clear();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Datos migrados a la nube')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error en la migración: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final settings = ref.watch(settingsProvider).value;
    final isLocal = session is LocalSession;

    final accountLabel = switch (session) {
      GoogleSession(:final user) => 'Cuenta Google: ${user.email ?? user.uid}',
      LocalSession(:final accountName) => 'Cuenta local: $accountName',
      _ => 'Sin sesión',
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!(settings?.legalTermsAccepted ?? false))
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: const Icon(Icons.warning_amber),
                title: const Text('Aviso legal pendiente'),
                subtitle:
                    const Text('Revisa y acepta el aviso de privacidad'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const LegalCenterScreen())),
              ),
            ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.store),
              title: Text(settings?.businessName ?? 'Mi Comercio'),
              subtitle: Text(accountLabel),
              trailing: const Icon(Icons.edit),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const BusinessSettingsScreen())),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.print),
              title: const Text('Impresora'),
              subtitle: const Text('Configurar impresora térmica'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PrinterSettingsScreen())),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.backup),
                  title: const Text('Respaldo de datos'),
                  // Estado de sincronización con la nube, esquina superior.
                  trailing: Chip(
                    avatar: Icon(
                      isLocal ? Icons.cloud_off : Icons.cloud_done,
                      size: 16,
                      color: isLocal ? Colors.orange.shade800 : Colors.green.shade800,
                    ),
                    label: Text(
                      isLocal ? 'Solo local' : 'Nube activa',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isLocal
                              ? Colors.orange.shade800
                              : Colors.green.shade800),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                if (isLocal) ...[
                  ListTile(
                    title: const Text('Exportar respaldo'),
                    subtitle: const Text('Comparte el archivo JSON con todos tus datos'),
                    trailing: const Icon(Icons.upload_file),
                    onTap: () => _exportBackup(context, ref),
                  ),
                  ListTile(
                    title: const Text('Restaurar respaldo'),
                    subtitle: const Text('Reemplaza los datos con un archivo JSON'),
                    trailing: const Icon(Icons.download),
                    onTap: () => _importBackup(context, ref),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.cloud_upload),
                    title: const Text('Subir datos a la nube'),
                    subtitle: const Text(
                        'Migra tus datos locales a tu cuenta de Google'),
                    onTap: () => _migrateToCloud(context, ref),
                  ),
                ] else
                  const ListTile(
                    title: Text('Datos en la nube'),
                    subtitle: Text('Con cuenta Google tus datos están en Firestore'),
                    trailing: Icon(Icons.cloud_done),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.file_download),
                  title: Text('Exportar datos a CSV'),
                  subtitle: Text('Compatible con Excel y Google Sheets'),
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.inventory_2),
                  title: const Text('Exportar productos'),
                  onTap: () => _exportCsv(
                      context, ref, 'productos',
                      (r) async => CsvExport.productsToCsv(
                          await r.observeProducts().first),
                      'productos_invenstock.csv'),
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.people),
                  title: const Text('Exportar clientes'),
                  onTap: () => _exportCsv(
                      context, ref, 'clientes',
                      (r) async => CsvExport.clientsToCsv(
                          await r.observeClients().first),
                      'clientes_invenstock.csv'),
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.receipt_long),
                  title: const Text('Exportar ventas'),
                  onTap: () => _exportCsv(
                      context, ref, 'ventas',
                      (r) async => CsvExport.salesToCsv(
                          await r.observeSales().first,
                          settings?.currencySymbol ?? r'$'),
                      'ventas_invenstock.csv'),
                ),
              ],
            ),
          ),
          const Divider(),
          // Mantenimiento colapsado por defecto: evita toques accidentales
          // en acciones destructivas. Todas piden confirmación.
          ExpansionTile(
            leading: const Icon(Icons.delete_sweep),
            title: const Text('Mantenimiento'),
            subtitle: const Text('Borrados y catálogo de demostración'),
            children: [
              ListTile(
                key: const Key('seed_sample_data_button'),
                dense: true,
                leading: const Icon(Icons.auto_fix_high),
                title: const Text('Cargar catálogo de demostración'),
                subtitle: const Text('Productos, proveedores y cliente de muestra'),
                onTap: () => _seedDemo(context, ref),
              ),
              ListTile(
                dense: true,
                title: const Text('Borrar productos'),
                onTap: () =>
                    _clearCollection(context, ref, 'productos', (r) => r.clearProducts()),
              ),
              ListTile(
                dense: true,
                title: const Text('Borrar clientes'),
                onTap: () =>
                    _clearCollection(context, ref, 'clientes', (r) => r.clearClients()),
              ),
              ListTile(
                dense: true,
                title: const Text('Borrar ventas'),
                onTap: () =>
                    _clearCollection(context, ref, 'ventas', (r) => r.clearSales()),
              ),
            ],
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.gavel),
            title: const Text('Centro legal y privacidad'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const LegalCenterScreen())),
          ),
          const AboutListTile(
            icon: Icon(Icons.point_of_sale),
            applicationName: 'InvenStock POS & Retail',
            applicationVersion: '1.5.0 • Flutter',
            applicationLegalese:
                'Sistema de Punto de Venta y Control de Inventarios',
            child: Text('Acerca de InvenStock'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Cerrar sesión', style: TextStyle(color: Colors.red)),
            onTap: () => _signOut(context, ref),
          ),
        ],
      ),
    );
  }
}
