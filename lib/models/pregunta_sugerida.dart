import 'package:equatable/equatable.dart';

import 'pregunta_reto.dart';

/// Pregunta del banco de sugeridas (`preguntas_sugeridas`).
///
/// Solo la leen empresas/admin. Puede traer `correcta` (conocimiento); la app
/// la usa para marcar ✓/✗ al revisar candidatos, nunca se muestra al estudiante.
class PreguntaSugerida extends Equatable {
  const PreguntaSugerida({
    required this.id,
    required this.tipo,
    required this.enunciado,
    required this.opciones,
    this.correcta,
    required this.categoria,
    this.areaSlug,
    required this.orden,
  });

  factory PreguntaSugerida.fromJson(Map<String, dynamic> j) => PreguntaSugerida(
        id: (j['id'] as num?)?.toInt() ?? 0,
        tipo: TipoPregunta.desdeCodigo(j['tipo'] as String?),
        enunciado: (j['enunciado'] ?? '') as String,
        opciones: List<String>.from((j['opciones'] as List?) ?? const []),
        correcta: _texto(j['correcta']),
        categoria: (j['categoria'] ?? 'General') as String,
        areaSlug: _texto(j['area_slug']),
        orden: (j['orden'] as num?)?.toInt() ?? 0,
      );

  final int id;
  final TipoPregunta tipo;
  final String enunciado;
  final List<String> opciones;
  final String? correcta;
  final String categoria;
  final String? areaSlug;
  final int orden;

  bool get tieneClave => _texto(correcta) != null;

  bool get esSeleccion => tipo == TipoPregunta.seleccionSimple;
  bool get esVerdaderoFalso => tipo == TipoPregunta.verdaderoFalso;
  bool get esDesarrollo => tipo == TipoPregunta.desarrollo;

  /// Copia editable para una tarjeta del formulario (no es un enlace).
  PreguntaReto comoPregunta(int orden) => PreguntaReto(
        orden: orden,
        tipo: tipo,
        enunciado: enunciado,
        opciones: List<String>.from(opciones),
        correcta: _texto(correcta),
      );

  static String? _texto(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  @override
  List<Object?> get props =>
      [id, tipo, enunciado, opciones, correcta, categoria, areaSlug, orden];
}
