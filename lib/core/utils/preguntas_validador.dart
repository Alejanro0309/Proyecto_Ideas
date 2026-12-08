import '../../models/pregunta_reto.dart';

/// Validación de las 3 preguntas del reto (mismas reglas del servidor).
///
/// Devuelven null si el campo es válido, o el mensaje en español.
class PreguntasValidador {
  const PreguntasValidador._();

  static const int enunciadoMin = 5;
  static const int enunciadoMax = 250;
  static const int opcionMax = 80;
  static const int opcionesMin = 2;
  static const int opcionesMax = 6;
  static const int desarrolloMin = 10;
  static const int desarrolloMax = 1000;

  static String? enunciado(String valor) {
    final t = valor.trim();
    if (t.length < enunciadoMin || t.length > enunciadoMax) {
      return 'Escribe el enunciado ($enunciadoMin a $enunciadoMax caracteres).';
    }
    return null;
  }

  static String? opciones(PreguntaReto p) {
    if (!p.esSeleccion) return null;
    final limpias = p.opciones.map((o) => o.trim()).where((o) => o.isNotEmpty);
    if (limpias.length < opcionesMin || limpias.length > opcionesMax) {
      return 'Cada pregunta de selección simple necesita de $opcionesMin a '
          '$opcionesMax opciones distintas (hasta $opcionMax caracteres cada '
          'una).';
    }
    if (limpias.any((o) => o.length > opcionMax)) {
      return 'Cada opción puede tener hasta $opcionMax caracteres.';
    }
    final normalizadas = limpias.map((o) => o.toLowerCase()).toList();
    if (normalizadas.toSet().length != normalizadas.length) {
      return 'Las opciones no pueden estar repetidas.';
    }
    return null;
  }

  static String? correcta(PreguntaReto p) {
    if (!p.tieneClave) return null;
    final c = p.correcta!.trim();
    if (p.esSeleccion) {
      final opciones = p.opciones.map((o) => o.trim()).toList();
      if (!opciones.contains(c)) {
        return 'La respuesta correcta no coincide con las opciones.';
      }
    } else if (p.esVerdaderoFalso) {
      if (c != 'Verdadero' && c != 'Falso') {
        return 'La respuesta correcta debe ser "Verdadero" o "Falso".';
      }
    } else {
      return 'El desarrollo no tiene respuesta correcta.';
    }
    return null;
  }

  /// Primer error de la pregunta (null si está completa).
  static String? errorDe(PreguntaReto p) {
    if (p.enunciado.trim().isEmpty) return 'Escribe el enunciado.';
    return enunciado(p.enunciado) ?? opciones(p) ?? correcta(p);
  }

  /// ¿La pregunta está completa y válida?
  static bool completa(PreguntaReto p) => errorDe(p) == null;

  /// ¿Las 3 preguntas están completas y son válidas?
  static bool estanCompletas(List<PreguntaReto> preguntas) =>
      preguntas.length == 3 && preguntas.every(completa);

  /// Respuestas válidas para postularse (desarrollo 10-1000).
  static String? respuesta(PreguntaReto p, String valor) {
    final t = valor.trim();
    if (t.isEmpty) return 'Responde esta pregunta.';
    if (p.esDesarrollo) {
      if (t.length < desarrolloMin) {
        return 'Escribe al menos $desarrolloMin caracteres.';
      }
      if (t.length > desarrolloMax) {
        return 'Máximo $desarrolloMax caracteres.';
      }
    }
    return null;
  }
}
