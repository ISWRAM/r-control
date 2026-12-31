import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/app_settings.dart';
import '../../models/client.dart';
import '../../models/product.dart';
import '../../models/sale.dart';
import '../../providers/providers.dart';
import '../../util/cart_persistence.dart';
import '../../util/success_feedback.dart';
import '../sales/ticket_receipt_dialog.dart';
import 'barcode_scanner_screen.dart';

/// Código escaneado que no corresponde a ningún producto: InventoryScreen
/// lo consume para abrir el editor con el barcode prellenado
/// (equivalente a prefilledBarcode + onPrefilledBarcodeHandled).
final prefilledBarcodeProvider =
    NotifierProvider<MutableValue<String?>, String?>(() => MutableValue(null));

/// Carrito de compras: equivalente al estado en MainActivity (rememberSaveable
/// + CartPersistence). Persiste en SharedPreferences y se reconcilia contra
/// el inventario cuando llegan los productos.
class CartController extends Notifier<List<CartItem>> {
  static const _prefsKey = 'pos_cart_items';

  @override
  List<CartItem> build() {
    ref.listen(productsProvider, (_, next) {
      final products = next.value;
      if (products != null && products.isNotEmpty) reconcile(products);
    });
    SharedPreferences.getInstance().then((p) {
      final json = p.getString(_prefsKey);
      if (json != null && json.isNotEmpty) {
        state = CartPersistence.fromJson(json);
      }
    });
    return const [];
  }

  void reconcile(List<Product> products) {
    final updated = CartPersistence.reconcile(state, products);
    if (!_sameItems(updated)) {
      state = updated;
      _persist();
    }
  }

  bool _sameItems(List<CartItem> other) {
    if (other.length != state.length) return false;
    for (var i = 0; i < other.length; i++) {
      final a = state[i];
      final b = other[i];
      if (a.product.id != b.product.id ||
          a.quantity != b.quantity ||
          a.customPrice != b.customPrice ||
          a.product.name != b.product.name ||
          a.product.salePrice != b.product.salePrice) {
        return false;
      }
    }
    return true;
  }

  void add(Product product) {
    final idx = state.indexWhere((c) => c.product.id == product.id);
    if (idx >= 0) {
      _replace(idx, quantity: state[idx].quantity + 1);
    } else {
      state = [...state, CartItem(product: product, quantity: 1)];
    }
    _persist();
  }

  void decrement(Product product) {
    final idx = state.indexWhere((c) => c.product.id == product.id);
    if (idx < 0) return;
    if (state[idx].quantity <= 1) {
      state = [...state]..removeAt(idx);
    } else {
      _replace(idx, quantity: state[idx].quantity - 1);
    }
    _persist();
  }

  void remove(Product product) {
    state = state.where((c) => c.product.id != product.id).toList();
    _persist();
  }

  void _replace(int idx, {double? quantity, double? customPrice}) {
    final item = state[idx];
    final updated = [...state];
    updated[idx] = CartItem(
      product: item.product,
      quantity: quantity ?? item.quantity,
      customPrice: customPrice ?? item.customPrice,
    );
    state = updated;
  }

  void clear() {
    state = const [];
    _persist();
  }

  void _persist() {
    SharedPreferences.getInstance()
        .then((p) => p.setString(_prefsKey, CartPersistence.toJson(state)));
  }
}

final cartProvider = NotifierProvider<CartController, List<CartItem>>(CartController.new);

class PosScreen extends ConsumerStatefulWidget {
  const PosScreen({super.key});

  @override
  ConsumerState<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends ConsumerState<PosScreen> {
  String _search = '';
  String _category = 'Todos';
  String? _unregisteredCode;
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  static String _fmtQty(double q) =>
      q == q.roundToDouble() ? q.toInt().toString() : q.toString();

  Future<void> _scan() async {
    final code = await Navigator.of(context).push<String>(
        MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()));
    if (code == null || !mounted) return;
    final products = ref.read(productsProvider).value ?? const <Product>[];
    final match = products.where((p) => p.barcode.trim() == code.trim()).firstOrNull;
    if (match != null) {
      ref.read(cartProvider.notifier).add(match);
      setState(() => _unregisteredCode = null);
    } else {
      setState(() {
        _search = code;
        _searchCtrl.text = code;
        _unregisteredCode = code.trim();
      });
    }
  }

  /// Cobro — port de CheckoutDialog: cliente, factura con RFC, método de
  /// pago, monto pagado y cambio.
  Future<void> _checkout(List<CartItem> cart) async {
    final settings = ref.read(settingsProvider).value ?? const AppSettings();
    final clients = ref.read(clientsProvider).value ?? const <Client>[];
    final cur = settings.currencySymbol;
    final isMexico = settings.countryFiscalRegime != 'USA';
    final subtotal = cart.fold<double>(0, (acc, i) => acc + i.subtotal);
    final tax = subtotal * settings.taxRate / 100;
    final total = subtotal + tax;
    final paidCtrl = TextEditingController(text: total.toStringAsFixed(2));
    final taxIdCtrl = TextEditingController();
    String method = 'EFECTIVO';
    Client? selectedClient;
    var isInvoice = false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final paid = double.tryParse(paidCtrl.text) ?? 0;
          final change = (paid - total).clamp(0.0, double.infinity);
          return AlertDialog(
            title: Text('Cobrar  •  $cur${total.toStringAsFixed(2)}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selectedClient?.id ?? '',
                    decoration: const InputDecoration(
                        labelText: 'Cliente', prefixIcon: Icon(Icons.person)),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Público General')),
                      for (final c in clients)
                        DropdownMenuItem(
                            value: c.id,
                            child: Text(
                                '${c.name}${c.taxId.isNotEmpty ? ' (${c.taxId})' : ''}',
                                overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() {
                      selectedClient =
                          clients.where((c) => c.id == v).firstOrNull;
                      if (isInvoice && taxIdCtrl.text.isEmpty) {
                        taxIdCtrl.text = selectedClient?.taxId ??
                            (isMexico ? 'XAXX010101000' : '');
                      }
                    }),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Generar Factura Electrónica'),
                    subtitle: Text(isMexico
                        ? 'Requiere RFC válido (CFDI 4.0)'
                        : 'Requiere EIN / Tax ID válido (IRS)'),
                    value: isInvoice,
                    onChanged: (v) => setState(() {
                      isInvoice = v;
                      if (v && taxIdCtrl.text.isEmpty) {
                        taxIdCtrl.text = selectedClient?.taxId ??
                            (isMexico ? 'XAXX010101000' : '');
                      }
                    }),
                  ),
                  if (isInvoice)
                    TextField(
                      controller: taxIdCtrl,
                      decoration: InputDecoration(
                          labelText: isMexico ? 'RFC receptor' : 'Tax ID'),
                    ),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'EFECTIVO', label: Text('Efectivo')),
                      ButtonSegment(value: 'TARJETA', label: Text('Tarjeta')),
                      ButtonSegment(value: 'TRANSFERENCIA', label: Text('Transf.')),
                    ],
                    selected: {method},
                    onSelectionChanged: (s) => setState(() => method = s.first),
                  ),
                  const SizedBox(height: 12),
                  if (method == 'EFECTIVO') ...[
                    TextField(
                      controller: paidCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: 'Pagó con ($cur)'),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      paid >= total
                          ? 'Cambio: $cur${change.toStringAsFixed(2)}'
                          : 'Falta: $cur${(total - paid).toStringAsFixed(2)}',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: paid >= total ? Colors.green : Colors.red),
                    ),
                  ] else
                    Text('Total a cobrar: $cur${total.toStringAsFixed(2)}'),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancelar')),
              FilledButton(
                onPressed: (method != 'EFECTIVO' || paid >= total) &&
                        (!isInvoice || taxIdCtrl.text.trim().isNotEmpty)
                    ? () => Navigator.pop(ctx, true)
                    : null,
                child: const Text('Confirmar cobro'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed != true || !mounted) return;
    final repo = await ref.read(repositoryProvider.future);
    final amountPaid =
        method == 'EFECTIVO' ? (double.tryParse(paidCtrl.text) ?? total) : total;
    // Mismo formato que PosScreen.kt — SalesAnalytics y la app Kotlin
    // parsean estas líneas para reportes: "Nx nombre @ $precio = $total".
    final itemsSummary = cart
        .map((i) =>
            '${_fmtQty(i.quantity)}x ${i.product.name} @ $cur${i.customPrice} = $cur${i.subtotal.toStringAsFixed(2)}')
        .join('\n');
    final folioPrefix = isInvoice ? 'FAC-' : 'TKT-';
    final sale = Sale(
      invoiceNumber:
          '$folioPrefix${DateTime.now().millisecondsSinceEpoch % 1000000}',
      clientId: selectedClient?.id ?? '',
      clientName: selectedClient?.name ?? 'Público General',
      clientTaxId: isInvoice
          ? taxIdCtrl.text.trim()
          : (selectedClient?.taxId ?? ''),
      itemsSummary: itemsSummary,
      subtotal: subtotal,
      tax: tax,
      total: total,
      paymentMethod: method,
      amountPaid: amountPaid,
      changeAmount: (amountPaid - total).clamp(0.0, double.infinity),
      isInvoice: isInvoice,
      createdAt: Timestamp.now(),
    );
    try {
      await repo.recordSale(sale, cart);
      ref.read(cartProvider.notifier).clear();
      if (mounted) {
        SuccessFeedback.show(context, message: 'Venta registrada');
        _showTicket(sale, settings);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error al registrar venta: $e')));
      }
    }
  }

  void _showTicket(Sale sale, AppSettings settings) {
    showTicketReceiptDialog(context, sale, settings);
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider).value ?? const <Product>[];
    final settings = ref.watch(settingsProvider).value ?? const AppSettings();
    final cart = ref.watch(cartProvider);
    final total = cart.fold<double>(
        0, (acc, i) => acc + i.subtotal * (1 + settings.taxRate / 100));
    final cur = settings.currencySymbol;

    var list = products;
    final categories = ['Todos', ...list.map((p) => p.category).toSet()];
    if (_category != 'Todos') {
      list = list.where((p) => p.category == _category).toList();
    }
    if (_search.isNotEmpty) {
      final q = _search.toLowerCase();
      list = list.where((p) =>
          p.name.toLowerCase().contains(q) ||
          p.barcode.toLowerCase().contains(q)).toList();
    }

    return SafeArea(
      bottom: false,
      child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Buscar o escanear producto',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                key: const Key('open_scanner_button'),
                icon: const Icon(Icons.qr_code_scanner),
                onPressed: _scan,
              ),
            ),
            onChanged: (v) => setState(() => _search = v),
          ),
        ),
        if (_unregisteredCode != null)
          MaterialBanner(
            key: const Key('unregistered_barcode_banner'),
            content: Text('Código no registrado: $_unregisteredCode'),
            actions: [
              TextButton(
                onPressed: () => setState(() => _unregisteredCode = null),
                child: const Text('Descartar'),
              ),
              FilledButton.tonal(
                onPressed: () {
                  ref.read(prefilledBarcodeProvider.notifier).set(_unregisteredCode);
                  // InventoryScreen lo consume y abre el editor.
                  ref.read(navIndexProvider.notifier).set(1);
                  // Limpia búsqueda/banner: al volver, la cuadrícula debe
                  // mostrar todo el catálogo, no filtrar por el código.
                  setState(() {
                    _unregisteredCode = null;
                    _search = '';
                    _searchCtrl.clear();
                  });
                },
                child: const Text('Registrar'),
              ),
            ],
          ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: [
              for (final c in categories)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: FilterChip(
                    label: Text(c),
                    selected: _category == c,
                    onSelected: (_) =>
                        setState(() => _category = _category == c ? 'Todos' : c),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: products.isEmpty
                      ? const Text('Sin productos. Regístralos en Inventario.')
                      : const Text('Sin coincidencias'))
              : GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate:
                      const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 180,
                    childAspectRatio: 1.4,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: list.length,
                  itemBuilder: (ctx, i) {
                    final p = list[i];
                    final inCart = cart.any((c) => c.product.id == p.id);
                    return Card(
                      color: inCart
                          ? Theme.of(ctx).colorScheme.primaryContainer
                          : null,
                      child: InkWell(
                        onTap: () => ref.read(cartProvider.notifier).add(p),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(p.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13)),
                              ),
                              Text(
                                p.isService
                                    ? 'Servicio'
                                    : 'Stock: ${_fmtQty(p.currentStock)} ${p.unit}',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: p.isLowStock ? Colors.red : null),
                              ),
                              Text('$cur${p.salePrice.toStringAsFixed(2)}',
                                  style: const TextStyle(fontSize: 12)),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (cart.isNotEmpty)
          Material(
            elevation: 8,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 160),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final item in cart)
                        ListTile(
                          dense: true,
                          title: Text(item.product.name,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                              '$cur${item.customPrice.toStringAsFixed(2)} c/u'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () => ref
                                    .read(cartProvider.notifier)
                                    .decrement(item.product),
                              ),
                              Text(_fmtQty(item.quantity)),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () => ref
                                    .read(cartProvider.notifier)
                                    .add(item.product),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon:
                                    const Icon(Icons.delete_outline, size: 20),
                                onPressed: () => ref
                                    .read(cartProvider.notifier)
                                    .remove(item.product),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Total: $cur${total.toStringAsFixed(2)}',
                          style:
                              const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            ref.read(cartProvider.notifier).clear(),
                        child: const Text('Vaciar'),
                      ),
                      FilledButton(
                        key: const Key('checkout_button'),
                        onPressed: () => _checkout(cart),
                        child: const Text('Cobrar'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
      ),
    );
  }
}
