import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/client.dart';
import '../../providers/providers.dart';

class ClientsScreen extends ConsumerWidget {
  const ClientsScreen({super.key});

  Future<void> _editClient(BuildContext context, WidgetRef ref, [Client? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final taxIdCtrl = TextEditingController(text: existing?.taxId ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Nuevo cliente' : 'Editar cliente'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre')),
              TextField(controller: taxIdCtrl, decoration: const InputDecoration(labelText: 'RFC / ID fiscal')),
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
      await repo.saveClient(Client(
        id: existing?.id ?? '',
        userId: existing?.userId ?? '',
        name: nameCtrl.text.trim(),
        taxId: taxIdCtrl.text.trim(),
        phone: phoneCtrl.text.trim(),
        email: emailCtrl.text.trim(),
        address: existing?.address ?? '',
        notes: existing?.notes ?? '',
        creditBalance: existing?.creditBalance ?? 0,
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
    final clientsAsync = ref.watch(clientsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Clientes')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editClient(context, ref),
        child: const Icon(Icons.person_add),
      ),
      body: clientsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (clients) => clients.isEmpty
            ? const Center(child: Text('Sin clientes registrados'))
            : ListView.builder(
                itemCount: clients.length,
                itemBuilder: (ctx, i) {
                  final c = clients[i];
                  return ListTile(
                    leading: const Icon(Icons.person),
                    title: Text(c.name),
                    subtitle: Text([c.phone, c.email].where((s) => s.isNotEmpty).join(' • ')),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final repo = await ref.read(repositoryProvider.future);
                        await repo.deleteClient(c.id);
                      },
                    ),
                    onTap: () => _editClient(context, ref, c),
                  );
                },
              ),
      ),
    );
  }
}
