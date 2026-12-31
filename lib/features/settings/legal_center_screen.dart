import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/app_settings.dart';
import '../../providers/providers.dart';
import '../../util/legal_documents.dart';

/// Port de LegalCenterSubpage: centro legal con los 4 documentos
/// y aceptación de términos (legalTermsAccepted).
class LegalCenterScreen extends ConsumerWidget {
  const LegalCenterScreen({super.key});

  Future<void> _acceptTerms(BuildContext context, WidgetRef ref) async {
    try {
      final repo = await ref.read(repositoryProvider.future);
      final current = ref.read(settingsProvider).value ?? const AppSettings();
      await repo.saveSettings(current.copyWith(
        legalTermsAccepted: true,
        legalTermsAcceptedAt: DateTime.now().toIso8601String(),
      ));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Términos aceptados')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value ?? const AppSettings();
    final isMexico = settings.countryFiscalRegime != 'USA';

    return Scaffold(
      appBar: AppBar(title: const Text('Centro legal y privacidad')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.verified_user),
              title: const Text('Estado de aceptación'),
              trailing: Chip(
                label: Text(
                  settings.legalTermsAccepted ? 'Vigente' : 'Pendiente',
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.bold),
                ),
                backgroundColor: settings.legalTermsAccepted
                    ? Colors.green.shade100
                    : Colors.orange.shade100,
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final doc in LegalDocType.values)
            Card(
              child: ListTile(
                leading: const Icon(Icons.description),
                title: Text(doc.title),
                subtitle: Text(doc.subtitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => LegalDocumentScreen(
                    docType: doc,
                    content: LegalDocuments.getContent(
                      doc,
                      isMexico,
                      settings.businessName,
                      settings.businessTaxId,
                    ),
                  ),
                )),
              ),
            ),
          const SizedBox(height: 12),
          if (!settings.legalTermsAccepted)
            FilledButton.icon(
              icon: const Icon(Icons.check),
              label: const Text('Acepto el Aviso de Privacidad y Términos'),
              onPressed: () => _acceptTerms(context, ref),
            ),
        ],
      ),
    );
  }
}

class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen(
      {super.key, required this.docType, required this.content});

  final LegalDocType docType;
  final String content;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(docType.shortName)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(content,
            style: const TextStyle(fontSize: 13, height: 1.5)),
      ),
    );
  }
}
