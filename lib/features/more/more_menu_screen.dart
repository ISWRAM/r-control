import 'package:material_ui/material_ui.dart';

import '../clients/clients_screen.dart';
import '../daily/daily_availability_screen.dart';
import '../expenses/expenses_screen.dart';
import '../purchase_orders/purchase_orders_screen.dart';
import '../raw_materials/raw_materials_screen.dart';
import '../reports/reports_screen.dart';
import '../suppliers/suppliers_screen.dart';

/// Equivalente a MoreMenuScreen + SECONDARY_NAV_DESTINATIONS:
/// los módulos que no caben en la barra inferior se alcanzan desde aquí.
class MoreMenuScreen extends StatelessWidget {
  const MoreMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.groups, 'Clientes', const ClientsScreen()),
      (Icons.local_shipping, 'Proveedores', const SuppliersScreen()),
      (Icons.shopping_bag, 'Órdenes de compra', const PurchaseOrdersScreen()),
      (Icons.science, 'Materia Prima', const RawMaterialsScreen()),
      (Icons.calendar_today, 'Disponibilidad del día', const DailyAvailabilityScreen()),
      (Icons.money_off, 'Gastos', const ExpensesScreen()),
      (Icons.bar_chart, 'Reportes', const ReportsScreen()),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Más')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (ctx, i) {
          final (icon, label, screen) = items[i];
          return Card(
            child: ListTile(
              leading: Icon(icon),
              title: Text(label),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(ctx).push(
                MaterialPageRoute(builder: (_) => screen),
              ),
            ),
          );
        },
      ),
    );
  }
}
