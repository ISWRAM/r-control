import 'package:material_ui/material_ui.dart';

/// Bottom sheet unificado de la app (estilo del checkout): se desliza de
/// abajo hacia arriba, máximo 90% de pantalla, handle de arrastre e icono
/// de cerrar. Reemplaza los AlertDialog modales.
///
/// [builder] es el contenido desplazable; [actionsBuilder] los botones de
/// la fila inferior (típicamente Cancelar / Confirmar). Ambos reciben el
/// contexto del sheet para poder cerrarlo con Navigator.pop(ctx, valor).
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required String title,
  required Widget Function(BuildContext ctx) builder,
  List<Widget> Function(BuildContext ctx)? actionsBuilder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.9),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              16, 0, 16, MediaQuery.viewInsetsOf(ctx).bottom + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold)),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              Flexible(child: SingleChildScrollView(child: builder(ctx))),
              if (actionsBuilder != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (final a in actionsBuilder(ctx))
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: a,
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
