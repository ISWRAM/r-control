import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

/// Port de LogoUtils.kt: decode de base64, compresión de imágenes elegidas
/// por el usuario y generación de logotipos prediseñados.
class LogoUtils {
  static Uint8List? decodeBase64(String base64Str) {
    if (base64Str.isEmpty) return null;
    try {
      final clean =
          base64Str.contains(',') ? base64Str.split(',').last : base64Str;
      return base64Decode(clean);
    } catch (_) {
      return null;
    }
  }

  /// Reescala a máximo [maxDimension] px y re-encoda a PNG base64.
  static String? processImageToBase64(Uint8List bytes, {int maxDimension = 240}) {
    try {
      final original = img.decodeImage(bytes);
      if (original == null) return null;
      final w = original.width;
      final h = original.height;
      final scale = w > h ? maxDimension / w : maxDimension / h;
      final resized = scale < 1.0
          ? img.copyResize(original,
              width: (w * scale).round().clamp(1, maxDimension),
              height: (h * scale).round().clamp(1, maxDimension))
          : original;
      return base64Encode(img.encodePng(resized));
    } catch (_) {
      return null;
    }
  }

  /// Logotipo prediseñado: rectángulo redondeado de color + inicial blanca.
  /// (Kotlin dibuja un emoji; aquí se usa la inicial de la categoría.)
  static String generatePresetLogoBase64(String category) {
    const size = 180;
    final color = switch (category) {
      'TIENDA' => img.ColorRgb8(0x0F, 0x76, 0x6E), // teal
      'ABARROTES' => img.ColorRgb8(0x02, 0x84, 0xC7), // sky
      'CAFETERIA' => img.ColorRgb8(0xB4, 0x53, 0x09), // amber
      'FARMACIA' => img.ColorRgb8(0x05, 0x96, 0x69), // emerald
      _ => img.ColorRgb8(0x47, 0x55, 0x69), // slate
    };
    final letter = switch (category) {
      'TIENDA' => 'T',
      'ABARROTES' => 'S',
      'CAFETERIA' => 'C',
      'FARMACIA' => 'F',
      _ => 'I',
    };
    final image = img.Image(width: size, height: size);
    img.fillRect(image, x1: 10, y1: 10, x2: size - 10, y2: size - 10, color: color);
    // Centrado aproximado con la fuente bitmap arial48 (~30px de ancho)
    img.drawString(image, letter,
        font: img.arial48, x: size ~/ 2 - 15, y: size ~/ 2 - 28,
        color: img.ColorRgb8(255, 255, 255));
    return base64Encode(img.encodePng(image));
  }
}

/// Equivalente a TicketLogoView: renderiza el logo base64 del comercio.
Widget ticketLogoView(String logoBase64, {double size = 64}) {
  final bytes = LogoUtils.decodeBase64(logoBase64);
  if (bytes == null) return const SizedBox.shrink();
  return ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: Image.memory(bytes,
        width: size, height: size, fit: BoxFit.contain,
        semanticLabel: 'Logotipo del comercio'),
  );
}
