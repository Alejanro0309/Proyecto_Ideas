import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Validación de la imagen de logo elegida por la empresa.
///
/// El tipo se detecta por los PRIMEROS BYTES, no por la extensión: un archivo
/// que no sea imagen renombrado a `.png` se rechaza igualmente.
class TipoImagen {
  const TipoImagen._(this.contentType, this.etiqueta);

  final String contentType;
  final String etiqueta;

  static const png = TipoImagen._('image/png', 'PNG');
  static const jpeg = TipoImagen._('image/jpeg', 'JPG');
  static const webp = TipoImagen._('image/webp', 'WebP');
}

/// Resultado de validar una imagen.
///
/// [esValido] = true → [tipo] tiene el contentType que hay que enviar.
/// [esValido] = false → [error] es el mensaje en español para el usuario.
class ValidacionImagen {
  const ValidacionImagen.ok(this.tipo) : esValido = true, error = null;
  const ValidacionImagen.fallo(this.error) : esValido = false, tipo = null;

  final bool esValido;
  final TipoImagen? tipo;
  final String? error;
}

class ValidadorImagen {
  const ValidadorImagen._();

  /// Tope de Storage (2 MB).
  static const int tamanoMaximo = 2097152;

  /// Mínimo de lado que debe medir la imagen.
  static const int minimoLado = 100;

  /// Firma PNG: 89 50 4E 47 0D 0A 1A 0A
  static final List<int> _firmaPng = [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  ];

  /// Valida tipo, peso y dimensiones. No lanza excepciones.
  static Future<ValidacionImagen> validar(Uint8List bytes) async {
    final tipo = _tipoPorBytes(bytes);
    if (tipo == null) {
      return const ValidacionImagen.fallo('El archivo debe ser PNG, JPG o WebP.');
    }
    if (bytes.length > tamanoMaximo) {
      return const ValidacionImagen.fallo('La imagen pesa más de 2 MB.');
    }
    final medidas = await _medidasEnAislamiento(bytes);
    if (medidas == null) {
      return const ValidacionImagen.fallo('No pudimos leer la imagen.');
    }
    if (medidas.$1 < minimoLado || medidas.$2 < minimoLado) {
      return const ValidacionImagen.fallo(
        'La imagen es muy pequeña (mínimo 100x100).',
      );
    }
    return ValidacionImagen.ok(tipo);
  }

  /// Reconoce el tipo mirando la cabecera del archivo.
  static TipoImagen? _tipoPorBytes(Uint8List b) {
    bool empiezaCon(List<int> firma) {
      if (b.length < firma.length) return false;
      for (var i = 0; i < firma.length; i++) {
        if (b[i] != firma[i]) return false;
      }
      return true;
    }

    if (empiezaCon(_firmaPng)) return TipoImagen.png;
    // JPEG: FF D8 FF
    if (empiezaCon(const [0xFF, 0xD8, 0xFF])) return TipoImagen.jpeg;
    // WebP: "RIFF" + 4 bytes + "WEBP"
    if (b.length >= 12 &&
        String.fromCharCodes(b.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(b.sublist(8, 12)) == 'WEBP') {
      return TipoImagen.webp;
    }
    return null;
  }

  /// Decodifica en un isolate aparte para no bloquear la UI con imágenes
  /// grandes. Devuelve (ancho, alto) o null si no se puede leer.
  static Future<(int, int)?> _medidasEnAislamiento(Uint8List bytes) async {
    try {
      return await compute(_leerMedidas, bytes);
    } catch (e) {
      debugPrint('[validar-imagen] no se pudo decodificar: $e');
      return null;
    }
  }

  static (int, int)? _leerMedidas(Uint8List bytes) {
    final decodificada = img.decodeImage(bytes);
    if (decodificada == null) return null;
    return (decodificada.width, decodificada.height);
  }
}
