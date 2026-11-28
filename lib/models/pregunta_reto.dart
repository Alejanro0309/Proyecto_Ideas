import 'package:equatable/equatable.dart';

/// Tipo de pregunta de un reto (valores exactos del servidor).
enum TipoPregunta {
  seleccionSimple('seleccion_simple', 'Selección simple'),
  verdaderoFalso('verdadero_falso', 'Verdadero o falso'),
  desarrollo('desarrollo', 'Desarrollo');

  const TipoPregunta(this.codigo, this.etiqueta);

  final String codigo;
  final String etiqueta;

  static const List<TipoPregunta> todos = [
    TipoPregunta.seleccionSimple,
    TipoPregunta.verdaderoFalso,
    TipoPregunta.desarrollo,
  ];

  /// Acepta los nombres viejos (`opcion`, `texto`) por si queda un reto sin
  /// migrar. Un valor desconocido cae en selección simple.
  static TipoPregunta desdeCodigo(String? codigo) {
    switch (codigo) {
      case 'verdadero_falso':
        return TipoPregunta.verdaderoFalso;
      case 'desarrollo':
      case 'texto':
        return TipoPregunta.desarrollo;
      case 'seleccion_simple':
      case 'opcion':
        return TipoPregunta.seleccionSimple;
    }
    return TipoPregunta.seleccionSimple;
  }
}

/// Pregunta de un reto (compartida por el detalle, el formulario de empresa y
/// el banco de sugeridas).
///
/// `correcta` es opcional y solo existe en selección simple y verdadero o
/// falso. El detalle del estudiante no la recibe.
class PreguntaReto extends Equatable {
  const PreguntaReto({
    required this.orden,
    required this.tipo,
    required this.enunciado,
    this.opciones = const [],
    this.correcta,
  });

  factory PreguntaReto.fromJson(Map<String, dynamic> j) => PreguntaReto(
        orden: (j['orden'] as num?)?.toInt() ?? 0,
        tipo: TipoPregunta.desdeCodigo(j['tipo'] as String?),
        enunciado: (j['enunciado'] ?? '') as String,
        opciones: List<String>.from((j['opciones'] as List?) ?? const []),
        correcta: _texto(j['correcta']),
      );

  final int orden;
  final TipoPregunta tipo;
  final String enunciado;
  final List<String> opciones;

  /// Respuesta correcta (opcional). NUNCA se muestra al estudiante.
  final String? correcta;

  bool get esSeleccion => tipo == TipoPregunta.seleccionSimple;
  bool get esVerdaderoFalso => tipo == TipoPregunta.verdaderoFalso;
  bool get esDesarrollo => tipo == TipoPregunta.desarrollo;

  bool get tieneClave => _texto(correcta) != null;

  Map<String, dynamic> toJson() => {
        'tipo': tipo.codigo,
        'enunciado': enunciado,
        if (tipo == TipoPregunta.seleccionSimple) 'opciones': opciones,
        if (tieneClave) 'correcta': correcta,
      };

  PreguntaReto copyWith({
    int? orden,
    TipoPregunta? tipo,
    String? enunciado,
    List<String>? opciones,
    String? correcta,
    bool limpiarCorrecta = false,
  }) =>
      PreguntaReto(
        orden: orden ?? this.orden,
        tipo: tipo ?? this.tipo,
        enunciado: enunciado ?? this.enunciado,
        opciones: opciones ?? this.opciones,
        correcta: limpiarCorrecta ? null : (correcta ?? this.correcta),
      );

  static String? _texto(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  @override
  List<Object?> get props => [orden, tipo, enunciado, opciones, correcta];
}
