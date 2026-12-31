import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/daily_availability.dart';
import '../../models/product.dart';
import '../../models/raw_material.dart';
import '../../providers/providers.dart';
import '../../util/app_sheet.dart';
import '../../util/daily_utils.dart';

class _Draft {
  final String targetType;
  final String targetId;
  final String name;
  final String unit;
  final double stock;
  final TextEditingController qty;
  bool checked;

  _Draft({
    required this.targetType,
    required this.targetId,
    required this.name,
    required this.unit,
    required this.stock,
    required this.qty,
    this.checked = false,
  });
}

/// Checklist diario: qué productos y materia prima vendible se ponen a la
/// venta hoy (o en la fecha elegida) y en qué cantidad.
class DailyAvailabilityScreen extends ConsumerStatefulWidget {
  const DailyAvailabilityScreen({super.key});

  @override
  ConsumerState<DailyAvailabilityScreen> createState() =>
      _DailyAvailabilityScreenState();
}

class _DailyAvailabilityScreenState
    extends ConsumerState<DailyAvailabilityScreen> {
  late DateTime _date = DateTime.now();
  final Map<String, _Draft> _drafts = {};
  bool _saving = false;

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

  /// Fecha en español sin depender de locales no inicializados de intl.
  static String _formatDay(DateTime d) {
    const weekdays = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
    const months = [
      'ene', 'feb', 'mar', 'abr', 'may', 'jun',
      'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
    ];
    return '${weekdays[d.weekday - 1]} ${d.day} ${months[d.month - 1]} ${d.year}';
  }

  @override
  void dispose() {
    for (final d in _drafts.values) {
      d.qty.dispose();
    }
    super.dispose();
  }

  void _changeDate(DateTime date) {
    setState(() {
      for (final d in _drafts.values) {
        d.qty.dispose();
      }
      _drafts.clear();
      _date = date;
    });
  }

  /// Construye el borrador a partir de los candidatos actuales y los
  /// registros existentes de la fecha elegida.
  void _ensureDrafts(
    List<DailyAvailability> entries,
    List<Product> products,
    List<RawMaterial> materials,
  ) {
    final key = dateKeyOf(_date);
    final existing = {for (final e in entries) e.id: e};

    void add(String type, String id, String name, String unit, double stock) {
      final k = '$type:$id';
      if (_drafts.containsKey(k)) return;
      final rec = existing[DailyAvailability.buildId(key, type, id)];
      _drafts[k] = _Draft(
        targetType: type,
        targetId: id,
        name: name,
        unit: unit,
        stock: stock,
        qty: TextEditingController(
            text: rec != null ? _fmt(rec.available) : ''),
        checked: rec != null && rec.available > 0,
      );
    }

    for (final p in products) {
      if (p.isService) continue;
      add('product', p.id, p.name, p.unit, p.currentStock);
    }
    for (final m in materials) {
      if (!m.availableForSale) continue;
      add('material', m.id, '${m.name} (materia prima)', m.unit, m.currentStock);
    }
  }

  /// Copia las cantidades de un día anterior como borrador (sin guardar).
  void _copyFromPrevious(
      List<DailyAvailability> entries, String fromDateKey) {
    final byTarget = {
      for (final e in entriesForDate(entries, fromDateKey))
        '${e.targetType}:${e.targetId}': e.available,
    };
    setState(() {
      for (final d in _drafts.values) {
        final v = byTarget['${d.targetType}:${d.targetId}'];
        if (v != null && v > 0) {
          d.checked = true;
          d.qty.text = _fmt(v);
        }
      }
    });
  }

  Future<void> _pickSourceDate(List<DailyAvailability> entries) async {
    final dates = recentDatesWithEntries(entries, DateTime.now());
    if (dates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Aún no hay días anteriores con registros')));
      return;
    }
    final picked = await showAppSheet<String>(
      context: context,
      title: 'Generar a partir de días anteriores',
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final d in dates)
            ListTile(
              title: Text(d),
              trailing: Text(
                  '${entriesForDate(entries, d).length} artículos',
                  style: const TextStyle(fontSize: 11)),
              onTap: () => Navigator.pop(ctx, d),
            ),
        ],
      ),
    );
    if (picked != null && mounted) {
      _copyFromPrevious(entries, picked);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final repo = await ref.read(repositoryProvider.future);
      final entries =
          ref.read(dailyAvailabilityProvider).value ?? const [];
      final key = dateKeyOf(_date);
      final existingIds = {
        for (final e in entries)
          if (e.dateKey == key) DailyAvailability.buildId(key, e.targetType, e.targetId)
      };
      for (final d in _drafts.values) {
        final qty = double.tryParse(d.qty.text) ?? 0;
        if (d.checked && qty > 0) {
          await repo.saveDailyAvailability(DailyAvailability(
            dateKey: key,
            targetType: d.targetType,
            targetId: d.targetId,
            targetName: d.name,
            unit: d.unit,
            available: qty,
          ));
        } else if (existingIds.contains(
            DailyAvailability.buildId(key, d.targetType, d.targetId))) {
          await repo.deleteDailyAvailability(
              DailyAvailability.buildId(key, d.targetType, d.targetId));
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Disponibilidad guardada')));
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
    final entries = ref.watch(dailyAvailabilityProvider).value ?? const [];
    final products = ref.watch(productsProvider).value ?? const <Product>[];
    final materials =
        ref.watch(rawMaterialsProvider).value ?? const <RawMaterial>[];
    _ensureDrafts(entries, products, materials);
    final checkedCount = _drafts.values.where((d) => d.checked).length;
    final dayLabel = _formatDay(_date);

    return Scaffold(
      appBar: AppBar(title: const Text('Disponibilidad del día')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(dayLabel,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        firstDate: DateTime.now().subtract(const Duration(days: 365 * 2)),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                        initialDate: _date,
                        helpText: 'Selecciona el día',
                      );
                      if (picked != null) _changeDate(picked);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.history, size: 18),
                  label: const Text('Generar'),
                  onPressed: () => _pickSourceDate(entries),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text('$checkedCount disponibles para $dayLabel',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13)),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => setState(() {
                    for (final d in _drafts.values) {
                      d.checked = false;
                      d.qty.clear();
                    }
                  }),
                  child: const Text('Desmarcar todo'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _drafts.isEmpty
                ? const Center(child: Text('Sin artículos para el checklist'))
                : ListView.builder(
                    itemCount: _drafts.length,
                    itemBuilder: (ctx, i) {
                      final d = _drafts.values.elementAt(i);
                      return Card(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        color: d.checked
                            ? Theme.of(ctx).colorScheme.primaryContainer
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          child: Row(
                            children: [
                              Checkbox(
                                value: d.checked,
                                onChanged: (v) => setState(
                                    () => d.checked = v ?? false),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(d.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600)),
                                    Text(
                                        'Stock: ${_fmt(d.stock)} ${d.unit}',
                                        style: const TextStyle(fontSize: 11)),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Todo el stock',
                                icon: const Icon(Icons.keyboard_double_arrow_up,
                                    size: 18),
                                onPressed: () => setState(() {
                                  d.checked = true;
                                  d.qty.text = _fmt(d.stock);
                                }),
                              ),
                              SizedBox(
                                width: 84,
                                child: TextField(
                                  controller: d.qty,
                                  enabled: d.checked,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    labelText: d.unit,
                                    isDense: true,
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            key: const Key('save_daily_availability_button'),
            icon: const Icon(Icons.save),
            label: Text(_saving ? 'Guardando…' : 'Guardar disponibilidad'),
            onPressed: _saving ? null : _save,
          ),
        ),
      ),
    );
  }
}