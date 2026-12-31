import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/firestore_inventory_repository.dart';
import '../data/inventory_repository.dart';
import '../data/local_inventory_repository.dart';
import '../models/app_settings.dart';
import '../models/client.dart';
import '../models/daily_availability.dart';
import '../models/expense.dart';
import '../models/product.dart';
import '../models/purchase_order.dart';
import '../models/production_batch.dart';
import '../models/raw_material.dart';
import '../models/sale.dart';
import '../models/supplier.dart';

// ---- Sesión: equivalente a AppUserSession en MainActivity.kt ----

sealed class AppSession {
  const AppSession();
}

class GoogleSession extends AppSession {
  final User user;
  const GoogleSession(this.user);
}

class LocalSession extends AppSession {
  final String accountName;
  const LocalSession(this.accountName);
}

final authStateProvider = StreamProvider<User?>(
  (ref) => FirebaseAuth.instance.authStateChanges(),
);

/// Persiste el nombre de la cuenta local en SharedPreferences,
/// igual que "local_account_name" en invenstock_session_prefs.xml.
class LocalAccountController extends Notifier<String?> {
  static const _key = 'local_account_name';

  @override
  String? build() {
    unawaited(_load());
    return null;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_key);
    if (name != null && name.isNotEmpty) state = name;
  }

  Future<void> signIn(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, name);
    state = name;
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    state = null;
  }
}

final localAccountProvider =
    NotifierProvider<LocalAccountController, String?>(LocalAccountController.new);

final sessionProvider = Provider<AppSession?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user != null) return GoogleSession(user);
  final local = ref.watch(localAccountProvider);
  if (local != null && local.isNotEmpty) return LocalSession(local);
  return null;
});

final repositoryProvider = FutureProvider<InventoryRepository>((ref) async {
  final session = ref.watch(sessionProvider);
  switch (session) {
    case GoogleSession():
      return FirestoreInventoryRepository();
    case LocalSession(:final accountName):
      final repo = LocalInventoryRepository(localAccountName: accountName);
      await repo.init();
      ref.onDispose(repo.dispose);
      return repo;
    case null:
      throw StateError('Sin sesión activa');
  }
});

Stream<T> _repoStream<T>(Ref ref, Stream<T> Function(InventoryRepository) select) {
  final repoAsync = ref.watch(repositoryProvider);
  return repoAsync.when(
    data: select,
    loading: () => const Stream.empty(),
    error: (_, _) => const Stream.empty(),
  );
}

final productsProvider = StreamProvider<List<Product>>(
  (ref) => _repoStream(ref, (r) => r.observeProducts()),
);

final clientsProvider = StreamProvider<List<Client>>(
  (ref) => _repoStream(ref, (r) => r.observeClients()),
);

final suppliersProvider = StreamProvider<List<Supplier>>(
  (ref) => _repoStream(ref, (r) => r.observeSuppliers()),
);

final purchaseOrdersProvider = StreamProvider<List<PurchaseOrder>>(
  (ref) => _repoStream(ref, (r) => r.observePurchaseOrders()),
);

final salesProvider = StreamProvider<List<Sale>>(
  (ref) => _repoStream(ref, (r) => r.observeSales()),
);

final expensesProvider = StreamProvider<List<Expense>>(
  (ref) => _repoStream(ref, (r) => r.observeExpenses()),
);

final settingsProvider = StreamProvider<AppSettings>(
  (ref) => _repoStream(ref, (r) => r.observeSettings()),
);

final rawMaterialsProvider = StreamProvider<List<RawMaterial>>(
  (ref) => _repoStream(ref, (r) => r.observeRawMaterials()),
);

final productionBatchesProvider = StreamProvider<List<ProductionBatch>>(
  (ref) => _repoStream(ref, (r) => r.observeProductionBatches()),
);

final dailyAvailabilityProvider = StreamProvider<List<DailyAvailability>>(
  (ref) => _repoStream(ref, (r) => r.observeDailyAvailability()),
);

/// Valor mutable simple — reemplaza al StateProvider retirado en Riverpod 3.
class MutableValue<T> extends Notifier<T> {
  MutableValue(this._initial);
  final T _initial;
  @override
  T build() => _initial;
  void set(T v) => state = v;
}

/// Índice de la barra de navegación inferior: permite que una pantalla
/// (p. ej. el banner de código no registrado del POS) cambie de tab.
final navIndexProvider =
    NotifierProvider<MutableValue<int>, int>(() => MutableValue(0));
