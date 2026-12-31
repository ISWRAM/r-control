import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/app_settings.dart';
import '../../models/client.dart';
import '../../models/product.dart';
import '../../models/raw_material.dart';
import '../../models/sale.dart';
import '../../providers/providers.dart';
import '../../util/cart_persistence.dart';
import '../../util/daily_utils.dart';
import '../../util/success_feedback.dart';
import '../daily/daily_availability_screen.dart';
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
  bool _checkoutOpen = false;
  String? _posViewOverride;

  /// Alterna cards/lista y guarda la preferencia en settings (Firestore o
  /// JSON local). Optimista: revierte si la escritura falla.
  Future<void> _setPosView(String mode) async {
    if (_posViewOverride == mode) return;
    setState(() => _posViewOverride = mode);
    try {
      final repo = await ref.read(repositoryProvider.future);
      final current = ref.read(settingsProvider).value ?? const AppSettings();
      await repo.saveSettings(current.copyWith(posViewMode: mode));
    } catch (_) {
      if (mounted) {
        setState(() => _posViewOverride = null);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudo guardar la preferencia')));
      }
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Clave de disponibilidad diaria para un producto de la cuadrícula
  /// (los materiales vendibles usan su id real bajo 'rm_').
  static String _dailyKey(Product p) => p.id.startsWith('rm_')
      ? 'material:${p.id.substring(3)}'
      : 'product:${p.id}';

  /// Agrega al carrito respetando la disponibilidad del día: si el artículo
  /// tiene registro para hoy, no se puede exceder el `remaining`.
  bool _addToCart(Product p, Map<String, double> todayMap) {
    final remaining = todayMap[_dailyKey(p)];
    final inCart = ref
        .read(cartProvider)
        .where((c) => c.product.id == p.id)
        .fold<double>(0, (acc, c) => acc + c.quantity);
    if (!canAddToCart(remaining, inCart)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Solo ${_fmtQty(remaining ?? 0)} disponibles hoy de ${p.name}')));
      return false;
    }
    ref.read(cartProvider.notifier).add(p);
    return true;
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

  /// Cobro — bottom sheet (máx 90% de pantalla): cliente, factura con RFC,
  /// método de pago con captura de últimos 4 dígitos (tarjeta) o folio de
  /// seguimiento (transferencia), monto pagado y cambio.
  Future<void> _checkout(List<CartItem> cart) async {
    // Anti-repetición: el sheet abre al instante; sin este guard cada toque
    // en Cobrar apilaba otro sheet (los clientes se cargan dentro, en vivo).
    if (_checkoutOpen) return;
    _checkoutOpen = true;
    try {
      await _doCheckout(cart);
    } finally {
      _checkoutOpen = false;
    }
  }

  Future<void> _doCheckout(List<CartItem> cart) async {
    final settings = ref.read(settingsProvider).value ?? const AppSettings();
    final cur = settings.currencySymbol;
    final isMexico = settings.countryFiscalRegime != 'USA';
    final subtotal = cart.fold<double>(0, (acc, i) => acc + i.subtotal);
    final tax = subtotal * settings.taxRate / 100;
    final total = subtotal + tax;
    final paidCtrl = TextEditingController(text: total.toStringAsFixed(2));
    final taxIdCtrl = TextEditingController();
    final cardCtrl = TextEditingController();
    final folioCtrl = TextEditingController();
    String method = 'EFECTIVO';
    Client? selectedClient;
    var isInvoice = false;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          // Clientes en vivo: abre al instante con caché y se actualiza solo.
          final clients = ref.watch(clientsProvider).value ?? const <Client>[];
          return StatefulBuilder(
        builder: (ctx, setState) {
          final paid = double.tryParse(paidCtrl.text) ?? 0;
          final change = (paid - total).clamp(0.0, double.infinity);
          // Comparación en centavos: 187.92 vs 187.92000000000002 por punto
          // flotante deshabilitaba el cobro con el monto exacto.
          final paidCents = (paid * 100).round();
          final totalCents = (total * 100).round();
          final paidEnough = paidCents >= totalCents;
          final cardValid = RegExp(r'^\d{4}$').hasMatch(cardCtrl.text.trim());
          final folioValid = folioCtrl.text.trim().isNotEmpty;
          final canConfirm =
              (method == 'EFECTIVO' ? paidEnough : true) &&
                  (method != 'TARJETA' || cardValid) &&
                  (method != 'TRANSFERENCIA' || folioValid) &&
                  (!isInvoice || taxIdCtrl.text.trim().isNotEmpty);
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.9),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                    16, 0, 16, MediaQuery.viewInsetsOf(ctx).bottom + 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                              'Cobrar  •  $cur${total.toStringAsFixed(2)}',
                              style: const TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.bold)),
                        ),
                        IconButton(
                          key: const Key('close_checkout_button'),
                          tooltip: 'Cerrar',
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx, false),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Confirmación de artículos antes de cobrar.
                    Container(
                      decoration: BoxDecoration(
                        color: Theme.of(ctx)
                            .colorScheme
                            .surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      constraints: const BoxConstraints(maxHeight: 160),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: cart.length,
                        itemBuilder: (_, i) {
                          final item = cart[i];
                          return ListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            leading: Text('${_fmtQty(item.quantity)}x',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                            title: Text(item.product.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                                '$cur${item.customPrice.toStringAsFixed(2)} c/u'),
                            trailing: Text(
                                '$cur${item.subtotal.toStringAsFixed(2)}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: selectedClient?.id ?? '',
                      isExpanded: true,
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
                        paidEnough
                            ? 'Cambio: $cur${change.toStringAsFixed(2)}'
                            : 'Falta: $cur${(total - paid).toStringAsFixed(2)}',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: paidEnough ? Colors.green : Colors.red),
                      ),
                    ] else ...[
                      Text('Total a cobrar: $cur${total.toStringAsFixed(2)}'),
                      if (method == 'TARJETA')
                        TextField(
                          key: const Key('card_last4_input'),
                          controller: cardCtrl,
                          keyboardType: TextInputType.number,
                          maxLength: 4,
                          decoration: InputDecoration(
                            labelText: 'Últimos 4 dígitos de la tarjeta',
                            counterText: '',
                            errorText: cardCtrl.text.isEmpty || cardValid
                                ? null
                                : 'Deben ser exactamente 4 dígitos',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      if (method == 'TRANSFERENCIA')
                        TextField(
                          key: const Key('transfer_folio_input'),
                          controller: folioCtrl,
                          decoration: InputDecoration(
                            labelText: 'Folio de seguimiento',
                            hintText: 'Referencia de la transferencia',
                            errorText: folioCtrl.text.isEmpty || folioValid
                                ? null
                                : 'Captura el folio de la operación',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const Key('confirm_checkout_button'),
                        onPressed:
                            canConfirm ? () => Navigator.pop(ctx, true) : null,
                        child: const Text('Confirmar cobro'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
          );
        },
      ),
    );

    if (confirmed != true || !mounted) return;

    // Revalidación final contra la disponibilidad del día.
    final daily = ref.read(dailyAvailabilityProvider).value ?? const [];
    final now = DateTime.now();
    for (final item in cart) {
      final key = _dailyKey(item.product);
      final remaining = todayAvailabilityMap(daily, now)[key];
      if (remaining != null && item.quantity > remaining) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Solo ${_fmtQty(remaining)} disponibles hoy de '
                '${item.product.name}')));
        return;
      }
    }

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
      cardLast4: method == 'TARJETA' ? cardCtrl.text.trim() : '',
      transferFolio: method == 'TRANSFERENCIA' ? folioCtrl.text.trim() : '',
      createdAt: Timestamp.now(),
    );
    try {
      await repo.recordSale(sale, cart, daily: daily);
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
    // Catálogo = productos + materia prima habilitada para venta directa.
    // Los materiales llevan id 'rm_<materialId>' para que recordSale
    // descuente su stock en la colección rawMaterials.
    final catalog = ref.watch(productsProvider).value ?? const <Product>[];
    final materials =
        ref.watch(rawMaterialsProvider).value ?? const <RawMaterial>[];
    final products = [
      ...catalog,
      for (final m in materials.where((m) => m.availableForSale))
        Product(
          id: 'rm_${m.id}',
          name: m.name,
          category: 'Materia Prima',
          salePrice: m.salePrice,
          currentStock: m.currentStock,
          unit: m.unit,
          minStock: 0,
        ),
    ];
    final settings = ref.watch(settingsProvider).value ?? const AppSettings();
    final viewMode = _posViewOverride ?? settings.posViewMode;
    final daily = ref.watch(dailyAvailabilityProvider).value ?? const [];
    final todayMap = todayAvailabilityMap(daily, DateTime.now());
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
          child: Row(
            children: [
              Expanded(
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
              const SizedBox(width: 4),
              IconButton(
                key: const Key('daily_availability_button'),
                tooltip: 'Disponibilidad del día',
                icon: const Icon(Icons.calendar_today),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const DailyAvailabilityScreen())),
              ),
              IconButton(
                key: const Key('pos_view_toggle'),
                tooltip: viewMode == 'grid' ? 'Cambiar a lista' : 'Cambiar a cards',
                icon: Icon(viewMode == 'grid' ? Icons.view_list : Icons.grid_view),
                onPressed: () =>
                    _setPosView(viewMode == 'grid' ? 'list' : 'grid'),
              ),
            ],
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
              : viewMode == 'list'
                  ? ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      itemCount: list.length,
                      itemBuilder: (ctx, i) {
                        final p = list[i];
                        final qty = cart
                            .where((c) => c.product.id == p.id)
                            .fold<double>(0, (acc, c) => acc + c.quantity);
                        final avail = todayMap[_dailyKey(p)];
                        return Card(
                          margin: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          color: qty > 0
                              ? Theme.of(ctx).colorScheme.primaryContainer
                              : null,
                          child: ListTile(
                            leading: Icon(p.isService
                                ? Icons.build
                                : Icons.inventory_2),
                            title: Text(p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                                '${p.isService ? 'Servicio' : avail != null ? 'Hoy: ${_fmtQty(avail)}' : 'Stock: ${_fmtQty(p.currentStock)} ${p.unit}'}'
                                '${p.category.isNotEmpty ? ' • ${p.category}' : ''}',
                                style: avail != null
                                    ? TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: avail <= 0
                                            ? Colors.red
                                            : Colors.green.shade700)
                                    : null),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('$cur${p.salePrice.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                if (qty > 0)
                                  Container(
                                    margin: const EdgeInsets.only(left: 8),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color:
                                          Theme.of(ctx).colorScheme.primary,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      _fmtQty(qty),
                                      style: TextStyle(
                                          color: Theme.of(ctx)
                                              .colorScheme
                                              .onPrimary,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12),
                                    ),
                                  ),
                              ],
                            ),
                            onTap: () => _addToCart(p, todayMap),
                          ),
                        );
                      },
                    )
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
                    final qty = cart
                        .where((c) => c.product.id == p.id)
                        .fold<double>(0, (acc, c) => acc + c.quantity);
                    final avail = todayMap[_dailyKey(p)];
                    return Stack(
                      children: [
                        Positioned.fill(
                          child: Card(
                            color: qty > 0
                                ? Theme.of(ctx).colorScheme.primaryContainer
                                : null,
                            child: InkWell(
                              onTap: () => _addToCart(p, todayMap),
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
                                          : avail != null
                                              ? 'Hoy: ${_fmtQty(avail)}'
                                              : 'Stock: ${_fmtQty(p.currentStock)} ${p.unit}',
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: avail != null
                                              ? (avail <= 0
                                                  ? Colors.red
                                                  : Colors.green.shade700)
                                              : (p.isLowStock
                                                  ? Colors.red
                                                  : null)),
                                    ),
                                    Text('$cur${p.salePrice.toStringAsFixed(2)}',
                                        style: const TextStyle(fontSize: 12)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Cantidad agregada al carrito, esquina superior.
                        if (qty > 0)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Theme.of(ctx).colorScheme.primary,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _fmtQty(qty),
                                style: TextStyle(
                                    color:
                                        Theme.of(ctx).colorScheme.onPrimary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
        ),
        if (cart.isNotEmpty)
          Material(
            elevation: 8,
            color: Theme.of(context).colorScheme.secondaryContainer,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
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
                                onPressed: () =>
                                    _addToCart(item.product, todayMap),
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
