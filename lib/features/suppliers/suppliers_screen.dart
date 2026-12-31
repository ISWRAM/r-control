import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/supplier.dart';
import '../../providers/providers.dart';

class SuppliersScreen extends ConsumerWidget {
  const SuppliersScreen({super.key});

  Future<void> _editSupplier(BuildContext context, WidgetRef ref, [Supplier? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final contactCtrl = TextEditingController(text: existing?.contactName ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Nuevo proveedor' : 'Editar proveedor'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre')),
              TextField(controller: contactCtrl, decoration: const InputDecoration(labelText: 'Contacto')),
              TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Teléfono')),
              TextField(controller: emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Correo')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
        ],
      ),
    );

    if (saved != true || !context.mounted) return;
    final repo = await ref.read(repositoryProvider.future);
    try {
      await repo.saveSupplier(Supplier(
        id: existing?.id ?? '',
        userId: existing?.userId ?? '',
        name: nameCtrl.text.trim(),
        contactName: contactCtrl.text.trim(),
        phone: phoneCtrl.text.trim(),
        email: emailCtrl.text.trim(),
        address: existing?.address ?? '',
        suppliedProductNames: existing?.suppliedProductNames ?? '',
        notes: existing?.notes ?? '',
        createdAt: existing?.createdAt,
      ));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al guardar: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suppliersAsync = ref.watch(suppliersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Proveedores')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editSupplier(context, ref),
        child: const Icon(Icons.add),
      ),
      body: suppliersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (suppliers) => suppliers.isEmpty
            ? const Center(child: Text('Sin proveedores registrados'))
            : ListView.builder(
                itemCount: suppliers.length,
                itemBuilder: (ctx, i) {
                  final s = suppliers[i];
                  return ListTile(
                    leading: const Icon(Icons.local_shipping),
                    title: Text(s.name),
                    subtitle: Text([s.contactName, s.phone].where((t) => t.isNotEmpty).join(' • ')),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final repo = await ref.read(repositoryProvider.future);
                        await repo.deleteSupplier(s.id);
                      },
                    ),
                    onTap: () => _editSupplier(context, ref, s),
                  );
                },
              ),
      ),
    );
  }
}
