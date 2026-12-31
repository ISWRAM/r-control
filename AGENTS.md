# AGENTS.md

Port a Flutter de InPos-Mobile (POS Android Kotlin+Compose+Firebase).
Objetivo: Android + iOS con un solo codebase; web como panel de administración.
El repo original está en `../InPos-Mobile` — su AGENTS.md tiene las convenciones
de dominio (esquema Firestore, ticket, impresión) que este port debe respetar.

## Build / verificación

```bash
export PATH="$HOME/dev/flutter/bin:$PATH"          # SDK en ~/dev/flutter (no en PATH)
export ANDROID_HOME="$LOCALAPPDATA/Android/Sdk"  # SDK de Android (no en PATH)
export ANDROID_SDK_ROOT="$ANDROID_HOME"

flutter analyze            # debe quedar en cero issues
flutter pub add <paquete>  # agregar dependencias (nunca editar pubspec a mano)
flutter build apk --debug  # APK en build/app/outputs/flutter-apk/app-debug.apk
```

- Flutter 3.50.4 / Dart 3.14.4 (instalado manualmente, sin admin).
- En esta versión `package:flutter/material.dart` está deprecado:
  usar `package:material_ui/material_ui.dart` en su lugar.
- `flutter doctor` marca falta `cmdline-tools`, pero los builds funcionan
  (plataformas y build-tools ya están en el SDK).
- Windows: `package:jni` (dep de `path_provider_android`) corre
  `configureCMakeDebug` por ABI y sus archivos `.cxx` fallan con
  "file is being used by another process" (no es Defender — está apagado).
  Mitigación ya aplicada en `android/gradle.properties`:
  `org.gradle.parallel=false` + `org.gradle.workers.max=1`. Si persiste:
  matar java.exe zombies, borrar `build/jni` y el `.cxx` del paquete
  en `%LOCALAPPDATA%\Pub\Cache\hosted\pub.dev\jni-*/android/.cxx`, reintentar.
- Firma compartida con la app Kotlin: `sharedDebug` apunta a
  `../../InPos-Mobile/debug.keystore` — mismo applicationId
  (`com.aistudio.invenstock.kzqp`) + misma firma = instala como UPDATE
  preservando sesión Firebase y datos locales.

## Arquitectura

- Estado con **Riverpod 3.x** (`Notifier`/`NotifierProvider`/`StreamProvider`).
  `AsyncValue` ya no tiene `valueOrNull` — usar `.value` (devuelve `T?`).
- `providers/providers.dart` — `sessionProvider` decide el repositorio:
  `GoogleSession` → `FirestoreInventoryRepository`,
  `LocalSession` (SharedPreferences `local_account_name`) → `LocalInventoryRepository`.
- `data/` — interfaz `InventoryRepository` + impl Firestore con mapeo
  explícito de campos (mismos nombres que el `toMap()` Kotlin; incluye
  `isService`, `isRefund`, `isInvoice`).
- `models/` — clases con `fromSnapshot` (Firestore), `fromLocalJson`/`toLocalJson`
  (mismo formato que `invenstock_local_data.json` del repo Kotlin).
- `printing/` — `EscPosBuilder` (CP850, tabla manual — Dart no trae CP850),
  `TicketPrintBuilder`, `PrinterConfig`/`PrinterConfigStore` (mismas keys
  SharedPreferences que el original). Transporte: `NetworkPrinterTransport`
  (TCP:9100, sin plugins). BT SPP/BLE pendiente de decisión de paquete.
- `util/ticket_formatter.dart` — fuente única de líneas de ticket
  (impresión, compartir-texto y PDF consumen `TicketFormatter.buildLines`).
- `features/` — pantallas por módulo. La barra inferior tiene Venta,
  Inventario, Ventas, **Más** (menú de módulos secundarios) y Ajustes —
  equivalente a `MAIN_NAV_DESTINATIONS` + `SECONDARY_NAV_DESTINATIONS`.
  Agregar módulos nuevos a `more_menu_screen.dart`.

## Convenciones portadas

- Textos de UI en español; widgets clave con `Key(...)` snake_case
  (equivalente a `Modifier.testTag`).
- El carrito vive en `cartProvider` (Notifier global), no dentro de
  `PosScreen` — sobrevive cambios de pantalla igual que el rememberSaveable
  del MainActivity.
- El stock solo se descuenta en bienes (`!isService`); los servicios no
  tienen stock ni cuentan como low stock.
- Config de impresora es local, no va a Firestore.

## Pendiente de la migración

- Impresión BT: elegir paquete (esc_pos_utils/printing no resolvían en pub;
  candidatos: `blue_thermal_printer` para SPP Android, `flutter_blue_plus`
  para BLE iOS). Probar con impresora BLE+WiFi real.
- `firebase_options.dart` para iOS/web (correr FlutterFire CLI con auth).
- Google Sign-In: registrar SHA-1 del keystore y OAuth de iOS en Firebase.
- Pantallas por refinar: editor de producto completo, servicios (tab),
  devoluciones (`recordRefund` ya está en el repo), demo data, respaldo
  local (equivalente a LocalBackupManager usando SAF/archivos).

## Edge-to-edge / SafeArea

Flutter 3.50 corre edge-to-edge en Android 15+: los `Scaffold` sin `AppBar`
(POS) dibujan bajo la status bar. Envuelve el contenido en
`SafeArea(bottom: false, ...)`. Los Scaffold con AppBar ya manejan el inset.

## TicketReceiptDialog

`features/sales/ticket_receipt_dialog.dart` es el port de
TicketReceiptDialog.kt — vista previa térmica con `RepaintBoundary`
(capturable a PNG) + botones etiquetados Imprimir/Compartir
(sub-diálogo Texto/PDF/Imagen)/Registrar devolución/Listo.
Compartirlo tanto desde POS como desde historial.

## Riverpod: no mutar providers durante build

`ref.read(x.notifier).set(...)` dentro de `build` lanza excepción al
notificar a los listeners. Para reaccionar a cambios de un provider en un
widget usa `ref.listen< T >(provider, (prev, next) { ... })` dentro de
`build` — el callback corre fuera del ciclo de construcción. Así consume
`prefilledBarcodeProvider` el editor de producto en InventoryScreen.

## Materia prima y recetas

- `RawMaterial` (colección `rawMaterials`): stock en unidad base (pza/g/ml),
  `unitCost` = última compra (totalCost/quantity), `barcode` opcional y
  `availableForSale`/`salePrice` para venderla directo en el POS con id `rm_`.
- `Product.recipe` = `[{materialId, quantity}]` (cantidad por unidad).
  `Product.madeToOrder` (bool) hace opcionales stock/mínimo y desactiva la
  alerta de bajo stock; la producción sigue siendo manual (no se descuentan
  ingredientes al vender). `product.isLowStock` ignora madeToOrder.
- `util/recipe_utils.dart` centraliza `recipeCost()` y `recipeIssues()`
  (material eliminado / cantidad inválida / stock insuficiente) — usadas por
  el editor y por Producir lote para bloquear la confirmación.

## Ajustes que se sincronizan por cuenta

- `AppSettings.posViewMode` ('grid'|'list') guarda la vista del POS.
- `AppSettings.themePrimaryColor/themeSecondaryColor` (ARGB int; 0 = por
  defecto indigo). `util/app_theme.dart` construye el tema; la paleta del
  logo se extrae con `palette_generator` en el editor del comercio.
- Tests unitarios en `test/` (`flutter test`): modelos, recetas y tema.

## Preparados, fabricación y caducidad

- `RawMaterial.recipe` (no vacía = preparado compuesto) y `shelfLifeDays`;
  `Product.shelfLifeDays` para productos con receta. `hasRecipeCycle()`
  (recipe_utils) bloquea auto-referencias y ciclos al guardar.
- `ProductionBatch` (colección `productionBatches`, targetType material|product):
  registra cada fabricación con `quantity`/`remaining` y `expiresAt`.
  Producir descuenta SOLO el stock directo de los ingredientes (no cascada).
- `discardBatch(batch, qty)` reduce el stock del objetivo y el `remaining`;
  ventas no descuentan lotes (sin FIFO).
- `util/production_utils.dart`: `daysUntil`, `batchStatus`
  (fresh/nearExpiry 1 día/expired/discarded), `expiryLabel/expiryColor` y
  `activeExpiryLegend` (lote activo más próximo a vencer) para tarjetas y
  diálogos. Solo advierte, nunca bloquea.
- `features/batches/batches_sheet.dart` muestra lotes y permite desechar
  (parcial) desde Materia Prima e Inventario.

## Disponibilidad del día

- `DailyAvailability` (colección `dailyAvailability`, id determinista
  `dateKey__targetType__targetId`): por fecha y artículo (producto o materia
  prima vendible) `available` (marcado para venta) y `remaining` (baja con
  ventas). `util/daily_utils.dart` centraliza fecha/mapa/guard.
- En `recordSale`, un artículo CON registro del día consume SOLO la
  disponibilidad (`consumeDailyAvailability`); sin registro conserva el
  descuento de stock. Devoluciones no restauran `remaining`.
- POS: etiqueta "Hoy: X" (verde/rojo), guard `canAddToCart` y revalidación
  en checkout. Pantalla: `features/daily/daily_availability_screen.dart`
  con fecha, cantidad, "todo el stock" y "Generar a partir de días
  anteriores". Acceso desde Venta (icono calendario) y Más.
