import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/auth/auth_screen.dart';
import 'features/inventory/inventory_screen.dart';
import 'features/more/more_menu_screen.dart';
import 'features/pos/pos_screen.dart';
import 'features/sales/sales_history_screen.dart';
import 'features/settings/settings_screen.dart';
import 'models/app_settings.dart';
import 'providers/providers.dart';
import 'util/app_theme.dart';

class InPosApp extends ConsumerWidget {
  const InPosApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value ?? const AppSettings();
    return MaterialApp(
      title: 'InPos',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(settings),
      home: const _SessionGate(),
    );
  }
}

/// Equivalente a la decisión currentSession en MainActivity.kt:
/// sin sesión → AuthScreen; con sesión → shell principal.
class _SessionGate extends ConsumerWidget {
  const _SessionGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session == null) return const AuthScreen();
    return const MainShell();
  }
}

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {

  static const _destinations = [
    NavigationDestination(icon: Icon(Icons.point_of_sale), label: 'Venta'),
    NavigationDestination(icon: Icon(Icons.inventory_2), label: 'Inventario'),
    NavigationDestination(icon: Icon(Icons.receipt_long), label: 'Ventas'),
    NavigationDestination(icon: Icon(Icons.more_horiz), label: 'Más'),
    NavigationDestination(icon: Icon(Icons.settings), label: 'Ajustes'),
  ];

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(navIndexProvider);
    final products = ref.watch(productsProvider).value ?? const [];
    final lowStock = products.where((p) => p.isLowStock).length;

    final screens = [
      const PosScreen(),
      const InventoryScreen(),
      const SalesHistoryScreen(),
      const MoreMenuScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: index, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) =>
            ref.read(navIndexProvider.notifier).set(i),
        destinations: [
          _destinations[0],
          NavigationDestination(
            icon: Badge(
              isLabelVisible: lowStock > 0,
              label: Text('$lowStock'),
              child: const Icon(Icons.inventory_2),
            ),
            label: 'Inventario',
          ),
          _destinations[2],
          _destinations[3],
          _destinations[4],
        ],
      ),
    );
  }
}
