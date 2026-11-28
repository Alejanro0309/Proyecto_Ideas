import 'package:supabase_flutter/supabase_flutter.dart';

/// Logos de empresa: bucket, ruta y URLs.
///
/// Las políticas de Storage solo permiten UNA ruta por empresa:
/// `<id del usuario>/logo` (sin extensión).
class LogoBucket {
  const LogoBucket._();

  static const String nombre = 'logos-empresas';

  /// Nombre fijo del archivo dentro de la carpeta de cada empresa.
  static const String archivo = 'logo';

  /// Tope de Storage: 2 MB (lo mismo que `file_size_limit` del bucket).
  static const int tamanoMaximoBytes = 2097152;

  /// Mínimo de lado que debe medir la imagen.
  static const int minimoLadoPx = 100;

  /// Ruta única permitida para una empresa.
  static String ruta(String empresaId) => '$empresaId/$archivo';
}

/// URL pública de un logo, con `?v=` para esquivar la caché.
class LogoUrls {
  const LogoUrls._();

  /// `getPublicUrl('<id>/logo')` + `?v=<versión>`.
  ///
  /// La versión la devuelve el servidor (`mi_logo_version()` /
  /// `logos_de_retos()`) y cambia al reemplazar el archivo.
  ///
  /// Devuelve null si Supabase aún no está inicializado (arranque, pruebas):
  /// el widget muestra el placeholder en lugar de romperse.
  static String? url(String empresaId, int? version) {
    final String base;
    try {
      base = Supabase.instance.client.storage
          .from(LogoBucket.nombre)
          .getPublicUrl(LogoBucket.ruta(empresaId));
    } catch (_) {
      return null;
    }
    if (version == null) return base;
    return '$base?v=$version';
  }
}

/// Iniciales de una empresa: la primera letra de las dos primeras palabras,
/// en mayúsculas. Devuelve '' si no hay nada que usar.
String inicialesEmpresa(String? nombre) {
  final limpio = (nombre ?? '').trim();
  if (limpio.isEmpty) return '';
  final palabras =
      limpio.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2);
  final letras = palabras.map((p) => p[0]).join().toUpperCase();
  return letras;
}
