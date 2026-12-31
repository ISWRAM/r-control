import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Port de EscPosBuilder.kt: genera el byte stream ESC/POS para impresoras
/// térmicas de 58mm/80mm. El texto se codifica en CP850 para que los acentos
/// impriman bien en impresoras que vienen en CP437 por defecto.
class EscPosBuilder {
  final BytesBuilder _out = BytesBuilder(copy: false);

  /// CP850 para los caracteres que aparecen en texto español/fiscal.
  /// Todo lo fuera de ASCII que no esté aquí se envía como '?'.
  static const Map<int, int> _cp850 = {
    0x00FC: 0x81, 0x00E9: 0x82, 0x00E2: 0x83, 0x00E4: 0x84, 0x00E0: 0x85,
    0x00E5: 0x86, 0x00E7: 0x87, 0x00EA: 0x88, 0x00EB: 0x89, 0x00E8: 0x8A,
    0x00EF: 0x8B, 0x00EE: 0x8C, 0x00EC: 0x8D, 0x00C4: 0x8E, 0x00C5: 0x8F,
    0x00C9: 0x90, 0x00E6: 0x91, 0x00C6: 0x92, 0x00F4: 0x93, 0x00F6: 0x94,
    0x00F2: 0x95, 0x00FB: 0x96, 0x00F9: 0x97, 0x00FF: 0x98, 0x00D6: 0x99,
    0x00DC: 0x9A, 0x00F8: 0x9B, 0x00A3: 0x9C, 0x00D8: 0x9D, 0x00D7: 0x9E,
    0x00E1: 0xA0, 0x00ED: 0xA1, 0x00F3: 0xA2, 0x00FA: 0xA3, 0x00F1: 0xA4,
    0x00D1: 0xA5, 0x00AA: 0xA6, 0x00BA: 0xA7, 0x00BF: 0xA8, 0x00AE: 0xA9,
    0x00AC: 0xAA, 0x00BD: 0xAB, 0x00BC: 0xAC, 0x00A1: 0xAD, 0x00AB: 0xAE,
    0x00BB: 0xAF, 0x00F7: 0xF6, 0x00B1: 0xF1,
  };

  static Uint8List _encodeCp850(String value) {
    final bytes = <int>[];
    for (final codeUnit in value.codeUnits) {
      if (codeUnit < 0x80) {
        bytes.add(codeUnit);
      } else {
        bytes.add(_cp850[codeUnit] ?? 0x3F);
      }
    }
    return Uint8List.fromList(bytes);
  }

  EscPosBuilder init() {
    _out.add(const [0x1B, 0x40]); // ESC @ -> reset
    _out.add(const [0x1B, 0x74, 0x02]); // ESC t 2 -> code page CP850
    return this;
  }

  EscPosBuilder alignLeft() => this.._out.add(const [0x1B, 0x61, 0x00]);
  EscPosBuilder alignCenter() => this.._out.add(const [0x1B, 0x61, 0x01]);
  EscPosBuilder alignRight() => this.._out.add(const [0x1B, 0x61, 0x02]);

  EscPosBuilder bold(bool enabled) =>
      this.._out.add([0x1B, 0x45, enabled ? 1 : 0]);

  EscPosBuilder doubleSize(bool enabled) =>
      this.._out.add([0x1D, 0x21, enabled ? 0x11 : 0x00]);

  EscPosBuilder text(String value) =>
      this.._out.add(_encodeCp850(value));

  EscPosBuilder line([String value = '']) =>
      text(value).._out.addByte(0x0A);

  EscPosBuilder feed([int lines = 1]) {
    if (lines >= 1 && lines <= 255) _out.add([0x1B, 0x64, lines]);
    return this;
  }

  /// Corte total; impresoras sin cuchilla lo ignoran.
  EscPosBuilder cut() {
    feed(3);
    _out.add(const [0x1D, 0x56, 0x00]);
    return this;
  }

  /// Imprime una imagen como raster monocromo (GS v 0).
  /// Píxeles transparentes cuentan como blanco.
  EscPosBuilder raster(img.Image bitmap, int maxWidthDots) {
    if (bitmap.width <= 0 || bitmap.height <= 0 || maxWidthDots <= 0) return this;

    final scaled = bitmap.width > maxWidthDots
        ? img.copyResize(bitmap,
            width: maxWidthDots,
            height: (bitmap.height * maxWidthDots / bitmap.width).round().clamp(1, 1 << 30))
        : bitmap;

    final width = scaled.width;
    final height = scaled.height;
    final bytesPerRow = (width + 7) ~/ 8;

    _out.add(const [0x1D, 0x76, 0x30, 0x00]); // GS v 0 modo normal
    _out.add([bytesPerRow & 0xFF, (bytesPerRow >> 8) & 0xFF]);
    _out.add([height & 0xFF, (height >> 8) & 0xFF]);

    for (var y = 0; y < height; y++) {
      for (var byteIndex = 0; byteIndex < bytesPerRow; byteIndex++) {
        var current = 0;
        for (var bit = 0; bit < 8; bit++) {
          final x = byteIndex * 8 + bit;
          if (x < width && _isBlack(scaled.getPixel(x, y))) {
            current |= 0x80 >> bit;
          }
        }
        _out.addByte(current);
      }
    }
    return this;
  }

  bool _isBlack(img.Pixel pixel) {
    if (pixel.a < 128) return false;
    final luminance = 0.299 * pixel.r + 0.587 * pixel.g + 0.114 * pixel.b;
    return luminance < 160;
  }

  Uint8List build() => _out.toBytes();
}

/// Decodifica logoBase64 (PNG/JPG guardado en Settings) a Image para raster().
img.Image? decodeLogoBase64(String base64Data) {
  try {
    final bytes = base64Decode(base64Data);
    return img.decodeImage(bytes);
  } catch (_) {
    return null;
  }
}
