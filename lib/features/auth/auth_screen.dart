import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/providers.dart';
import 'google_auth.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _localNameCtrl = TextEditingController();
  bool _busy = false;

  Future<void> _signInGoogle() async {
    setState(() => _busy = true);
    try {
      await signInWithGoogle();
      await ref.read(localAccountProvider.notifier).clear();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al iniciar sesión: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signInLocal() async {
    final name = _localNameCtrl.text.trim();
    if (name.isEmpty) return;
    await ref.read(localAccountProvider.notifier).signIn(name);
  }

  @override
  void dispose() {
    _localNameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.point_of_sale, size: 64),
                const SizedBox(height: 12),
                Text('InPos',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 8),
                Text(
                  'Punto de venta: inventario, ventas y tickets',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 32),
                FilledButton.icon(
                  key: const Key('google_sign_in_button'),
                  onPressed: _busy ? null : _signInGoogle,
                  icon: const Icon(Icons.login),
                  label: const Text('Continuar con Google'),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tus datos se sincronizan en la nube',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('local_account_name_field'),
                  controller: _localNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre de tu comercio',
                    hintText: 'Ej. Taller López',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  key: const Key('local_sign_in_button'),
                  onPressed: _busy ? null : _signInLocal,
                  child: const Text('Usar cuenta local (sin nube)'),
                ),
                const SizedBox(height: 8),
                Text(
                  'Los datos quedan solo en este dispositivo',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
