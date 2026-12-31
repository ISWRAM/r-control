import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/app_settings.dart';
import '../../providers/providers.dart';
import '../../util/legal_validation.dart';
import '../../util/logo_utils.dart';

/// Port combinado de BusinessBrandingSubpage + FiscalTaxesSubpage:
/// datos del comercio, logotipo y parámetros fiscales (país, RFC, CP, IVA).
class BusinessSettingsScreen extends ConsumerStatefulWidget {
  const BusinessSettingsScreen({super.key});

  @override
  ConsumerState<BusinessSettingsScreen> createState() =>
      _BusinessSettingsScreenState();
}

class _BusinessSettingsScreenState
    extends ConsumerState<BusinessSettingsScreen> {
  late final TextEditingController _name;
  late final TextEditingController _taxId;
  late final TextEditingController _address;
  late final TextEditingController _phone;
  late final TextEditingController _postal;
  late final TextEditingController _taxRate;
  late final TextEditingController _currency;
  late final TextEditingController _header;
  late final TextEditingController _footer;
  late String _country;
  late String _logoBase64;
  bool _saving = false;

  FiscalCountry get _fiscal => FiscalCountry.fromCode(_country);

  @override
  void initState() {
    super.initState();
    final s = ref.read(settingsProvider).value ?? const AppSettings();
    _name = TextEditingController(text: s.businessName);
    _taxId = TextEditingController(text: s.businessTaxId);
    _address = TextEditingController(text: s.businessAddress);
    _phone = TextEditingController(text: s.businessPhone);
    _postal = TextEditingController(text: s.postalCode);
    _taxRate = TextEditingController(text: '${s.taxRate}');
    _currency = TextEditingController(text: s.currencySymbol);
    _header = TextEditingController(text: s.ticketHeader);
    _footer = TextEditingController(text: s.ticketFooter);
    _country = s.countryFiscalRegime;
    _logoBase64 = s.logoBase64;
    // Refresco en vivo para la vista previa del ticket.
    for (final c in [
      _name, _taxId, _address, _phone, _postal, _currency, _header, _footer,
    ]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [
      _name, _taxId, _address, _phone, _postal, _taxRate, _currency,
      _header, _footer,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onCountryChange(String code) {
    setState(() {
      _country = code;
      if (code == 'MEXICO') {
        if (const {'', '0', '8.25'}.contains(_taxRate.text.trim())) {
          _taxRate.text = '16.0';
        }
        if (const {'', '12-3456789'}.contains(_taxId.text.trim())) {
          _taxId.text = 'XAXX010101000';
        }
        if (const {'', '90210'}.contains(_postal.text.trim())) {
          _postal.text = '06000';
        }
      } else {
        if (const {'', '16.0'}.contains(_taxRate.text.trim())) {
          _taxRate.text = '8.25';
        }
        if (const {'', 'XAXX010101000'}.contains(_taxId.text.trim())) {
          _taxId.text = '12-3456789';
        }
        if (const {'', '06000'}.contains(_postal.text.trim())) {
          _postal.text = '90210';
        }
      }
    });
  }

  Future<void> _pickLogo() async {
    final files = await FilePicker.pickFiles(type: FileType.image);
    if (files.isEmpty) return;
    final bytes = await files.first.readAsBytes();
    final b64 = LogoUtils.processImageToBase64(bytes);
    if (b64 == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Imagen no válida')));
      }
      return;
    }
    setState(() => _logoBase64 = b64);
  }

  Future<void> _save() async {
    final taxIdResult = LegalValidation.validateTaxId(_taxId.text, _fiscal);
    final postalResult =
        LegalValidation.validatePostalCode(_postal.text, _fiscal);
    final phoneResult = LegalValidation.validatePhoneNumber(_phone.text);
    final invalid = [taxIdResult, postalResult, phoneResult]
        .where((r) => !r.isValid)
        .map((r) => r.errorMessage)
        .join('\n');
    if (invalid.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(invalid)));
      return;
    }
    setState(() => _saving = true);
    try {
      final repo = await ref.read(repositoryProvider.future);
      final current =
          ref.read(settingsProvider).value ?? const AppSettings();
      await repo.saveSettings(current.copyWith(
        businessName:
            _name.text.trim().isEmpty ? 'Mi Comercio' : _name.text.trim(),
        businessTaxId: _taxId.text.trim().toUpperCase(),
        businessAddress: _address.text.trim(),
        businessPhone: _phone.text.trim(),
        postalCode: _postal.text.trim(),
        taxRate: double.tryParse(_taxRate.text) ?? current.taxRate,
        currencySymbol:
            _currency.text.trim().isEmpty ? r'$' : _currency.text.trim(),
        ticketHeader: _header.text,
        ticketFooter: _footer.text,
        countryFiscalRegime: _country,
        logoBase64: _logoBase64,
      ));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Datos guardados y sincronizados')));
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error al guardar: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final taxIdValidation =
        LegalValidation.validateTaxId(_taxId.text, _fiscal);
    final postalValidation =
        LegalValidation.validatePostalCode(_postal.text, _fiscal);

    return Scaffold(
      appBar: AppBar(title: const Text('Datos del comercio')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // --- Logotipo ---
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Logotipo del comercio',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: Theme.of(context).colorScheme.outlineVariant),
                        ),
                        child: _logoBase64.isNotEmpty
                            ? ticketLogoView(_logoBase64, size: 70)
                            : const Icon(Icons.storefront, size: 32),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FilledButton.icon(
                              key: const Key('select_logo_button'),
                              icon: const Icon(Icons.photo_library, size: 16),
                              label: Text(_logoBase64.isNotEmpty
                                  ? 'Cambiar logo'
                                  : 'Seleccionar foto'),
                              onPressed: _pickLogo,
                            ),
                            if (_logoBase64.isNotEmpty)
                              OutlinedButton.icon(
                                key: const Key('remove_logo_button'),
                                icon: const Icon(Icons.delete, size: 16),
                                label: const Text('Eliminar logo'),
                                onPressed: () =>
                                    setState(() => _logoBase64 = ''),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text('O usa un logotipo prediseñado:',
                      style: TextStyle(fontSize: 11)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final (code, label) in [
                        ('TIENDA', 'Tienda'),
                        ('CAFETERIA', 'Café'),
                        ('FARMACIA', 'Farmacia'),
                        ('ABARROTES', 'Súper'),
                      ])
                        ActionChip(
                          label: Text(label),
                          onPressed: () => setState(() =>
                              _logoBase64 =
                                  LogoUtils.generatePresetLogoBase64(code)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // --- Datos del comercio ---
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                      controller: _name,
                      decoration: const InputDecoration(
                          labelText: 'Nombre del comercio')),
                  TextField(
                      controller: _address,
                      decoration:
                          const InputDecoration(labelText: 'Dirección')),
                  TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration:
                          const InputDecoration(labelText: 'Teléfono')),
                  TextField(
                      controller: _header,
                      decoration: const InputDecoration(
                          labelText: 'Encabezado de ticket')),
                  TextField(
                      controller: _footer,
                      decoration:
                          const InputDecoration(labelText: 'Pie de ticket')),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // --- Parámetros fiscales ---
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('País y régimen normativo',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilterChip(
                          key: const Key('fiscal_mexico_chip'),
                          selected: _country == 'MEXICO',
                          label: const Text('México (SAT)'),
                          onSelected: (_) => _onCountryChange('MEXICO'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilterChip(
                          key: const Key('fiscal_usa_chip'),
                          selected: _country == 'USA',
                          label: const Text('EE. UU. (IRS)'),
                          onSelected: (_) => _onCountryChange('USA'),
                        ),
                      ),
                    ],
                  ),
                  TextField(
                    key: const Key('business_tax_id_input'),
                    controller: _taxId,
                    onChanged: (v) {
                      final f = LegalValidation.formatTaxIdInput(v, _fiscal);
                      if (f != v) {
                        _taxId.value = TextEditingValue(
                            text: f,
                            selection:
                                TextSelection.collapsed(offset: f.length));
                      }
                      setState(() {});
                    },
                    decoration: InputDecoration(
                      labelText: _fiscal.taxIdLabel,
                      hintText: _fiscal.taxIdPlaceholder,
                      errorText:
                          _taxId.text.isEmpty || taxIdValidation.isValid
                              ? null
                              : taxIdValidation.errorMessage,
                    ),
                  ),
                  TextField(
                    controller: _postal,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: _fiscal == FiscalCountry.mexico
                          ? 'Código Postal Fiscal (SAT)'
                          : 'ZIP Code (State Tax)',
                      errorText:
                          _postal.text.isEmpty || postalValidation.isValid
                              ? null
                              : postalValidation.errorMessage,
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                            controller: _currency,
                            decoration: const InputDecoration(
                                labelText: 'Símbolo de moneda')),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                            controller: _taxRate,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                                labelText: _fiscal == FiscalCountry.mexico
                                    ? 'IVA General (%)'
                                    : 'Sales Tax (%)')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // --- Vista previa en vivo del ticket térmico ---
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('Vista previa en vivo del ticket térmico',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 8),
          Card(
            color: const Color(0xFFFAFAFA),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: const BorderSide(color: Color(0xFFCBD5E1)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  if (_logoBase64.isNotEmpty)
                    Padding(
                      key: const Key('preview_ticket_logo'),
                      padding: const EdgeInsets.only(bottom: 6),
                      child: ticketLogoView(_logoBase64, size: 56),
                    ),
                  Text(
                    _name.text.isEmpty
                        ? 'MI COMERCIO'
                        : _name.text.toUpperCase(),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Colors.black),
                  ),
                  if (_taxId.text.isNotEmpty || _postal.text.isNotEmpty)
                    Text(
                      _country == 'MEXICO'
                          ? 'RFC: ${_taxId.text.isEmpty ? 'XAXX010101000' : _taxId.text} • C.P. ${_postal.text}'
                          : 'EIN/TAX ID: ${_taxId.text.isEmpty ? '12-3456789' : _taxId.text} • ZIP ${_postal.text}',
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF475569)),
                    ),
                  if (_address.text.isNotEmpty)
                    Text(_address.text,
                        style: const TextStyle(
                            fontSize: 10, color: Color(0xFF475569))),
                  const SizedBox(height: 4),
                  const _PreviewSep(),
                  Text(
                    _header.text.isEmpty
                        ? '¡Gracias por su compra!'
                        : _header.text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 11, color: Color(0xFF334155)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '1x Producto Ejemplo .......... ${_currency.text.isEmpty ? r'$' : _currency.text} 25.00',
                    style: const TextStyle(
                        fontSize: 11, fontFamily: 'monospace'),
                  ),
                  Text(
                    'TOTAL: ${_currency.text.isEmpty ? r'$' : _currency.text} 25.00',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const _PreviewSep(),
                  Text(
                    _footer.text.isEmpty
                        ? 'Conserve su ticket para aclaraciones.'
                        : _footer.text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 10, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('save_settings_button'),
            icon: const Icon(Icons.save),
            label: Text(_saving ? 'Guardando…' : 'Guardar'),
            onPressed: _saving ? null : _save,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _PreviewSep extends StatelessWidget {
  const _PreviewSep();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 2),
        child: Text('- - - - - - - - - - - - - - - -',
            style: TextStyle(
                fontFamily: 'monospace', color: Color(0xFF94A3B8))),
      );
}
