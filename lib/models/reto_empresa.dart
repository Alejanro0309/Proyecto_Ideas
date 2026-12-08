import 'package:equatable/equatable.dart';

import 'pregunta_reto.dart';

/// Fecha tolerante a null: si el campo viene vacío o con formato raro, se
/// usa la época. Así una fila malformada no rompe toda la lista.
DateTime? _parseFecha(dynamic valor) {
  if (valor is String && valor.isNotEmpty) {
    return DateTime.tryParse(valor);
  }
  if (valor is DateTime) return valor;
  return null;
}

/// Fecha obligatoria: si viene vacía, se usa la época en lugar de reventar.
DateTime _parseFechaObligatorio(dynamic valor) =>
    _parseFecha(valor) ?? DateTime.fromMillisecondsSinceEpoch(0);

/// Estado visible de un reto de la empresa, calculado en UN solo lugar a
/// partir de los contadores que devuelve `mis_retos_empresa`.
///
/// Se usa en el Panel, en la lista de "Mis retos", en los filtros, en las
/// tarjetas y en el contador naranja de la barra: así nunca hay dos
/// definiciones distintas de "en qué estado está este reto".
enum EstadoVisibleReto { borrador, cerrado, enCurso, publicado }

/// Reto de la empresa con contadores (función `mis_retos_empresa`).
class RetoEmpresa extends Equatable {
  const RetoEmpresa({
    required this.id,
    required this.titulo,
    required this.areaNombre,
    required this.estado,
    required this.cupos,
    required this.presupuestoUsd,
    required this.duracionDias,
    required this.fechaLimite,
    required this.creadoEn,
    required this.candidatosPendientes,
    required this.enCurso,
    required this.enRevision,
    required this.completados,
  });

  factory RetoEmpresa.fromJson(Map<String, dynamic> j) => RetoEmpresa(
        id: (j['reto_id'] as String?) ?? '',
        titulo: (j['titulo'] as String?) ?? 'Sin título',
        areaNombre: (j['area_nombre'] as String?) ?? '',
        estado: (j['estado'] as String?) ?? 'borrador',
        cupos: (j['cupos'] as num?)?.toInt() ?? 0,
        presupuestoUsd: (j['presupuesto_usd'] as num?)?.toInt() ?? 0,
        duracionDias: (j['duracion_dias'] as num?)?.toInt() ?? 0,
        fechaLimite: _parseFechaObligatorio(j['fecha_limite']),
        creadoEn: _parseFechaObligatorio(j['creado_en']),
        candidatosPendientes:
            (j['candidatos_pendientes'] as num?)?.toInt() ?? 0,
        enCurso: (j['en_curso'] as num?)?.toInt() ?? 0,
        enRevision: (j['en_revision'] as num?)?.toInt() ?? 0,
        completados: (j['completados'] as num?)?.toInt() ?? 0,
      );
  final String id;
  final String titulo;
  final String areaNombre;
  final String estado;
  final int cupos;
  final int presupuestoUsd;
  final int duracionDias;
  final DateTime fechaLimite;
  final DateTime creadoEn;
  final int candidatosPendientes;
  final int enCurso;
  final int enRevision;
  final int completados;

  int get cuposOcupados => enCurso + enRevision + completados;
  bool get cuposCompletos => cuposOcupados >= cupos;

  /// ¿Hay al menos un estudiante elegido que todavía no termina?
  bool get tieneTrabajoActivo => enCurso > 0 || enRevision > 0;

  /// El servidor ya lo dio por cerrado o completado a mano.
  bool get cerradoPorServidor => estado == 'cerrado' || estado == 'completado';

  /// Regla de negocio del estado visible. Orden de prioridad:
  ///   1. Borrador.
  ///   2. Cerrado: cerrado/completado en el servidor, o sin trabajo activo
  ///      (en_curso = 0 y en_revision = 0) con al menos un completado.
  ///   3. En curso: hay al menos un elegido sin terminar.
  ///   4. Publicado: abierto a postulaciones, nadie trabajando.
  ///
  /// Los cupos ocupados (`cuposCompletos`) NO deciden el estado: solo se usan
  /// para "Cupos 1/3" y para deshabilitar "Seleccionar".
  EstadoVisibleReto get estadoVisible {
    if (estado == 'borrador') return EstadoVisibleReto.borrador;
    if (cerradoPorServidor) return EstadoVisibleReto.cerrado;
    if (!tieneTrabajoActivo && completados > 0)
      return EstadoVisibleReto.cerrado;
    if (tieneTrabajoActivo) return EstadoVisibleReto.enCurso;
    return EstadoVisibleReto.publicado;
  }

  /// Badge verde "Completado". Si no hay completados, es el badge gris
  /// "Cerrado".
  bool get esCompletado =>
      estadoVisible == EstadoVisibleReto.cerrado && completados > 0;

  /// Etiqueta del filtro de "Mis retos" que le corresponde.
  String get filtroVisible => switch (estadoVisible) {
        EstadoVisibleReto.borrador => 'borrador',
        EstadoVisibleReto.cerrado => 'cerrado',
        EstadoVisibleReto.enCurso => 'en_curso',
        EstadoVisibleReto.publicado => 'publicado',
      };

  @override
  List<Object?> get props => [id, estado, enCurso, enRevision, completados];
}

/// Reto editable (función `detalle_reto_empresa`).
class RetoEditable extends Equatable {
  const RetoEditable({
    required this.id,
    required this.titulo,
    required this.descripcion,
    required this.entregables,
    required this.areaSlug,
    required this.areaNombre,
    required this.duracionDias,
    required this.presupuestoUsd,
    required this.fechaLimite,
    required this.estado,
    required this.cupos,
    required this.habilidades,
    required this.preguntas,
    required this.bloqueado,
  });

  factory RetoEditable.fromJson(Map<String, dynamic> j) => RetoEditable(
        id: (j['id'] as String?) ?? '',
        titulo: (j['titulo'] as String?) ?? 'Sin título',
        descripcion: (j['descripcion'] as String?) ?? '',
        entregables: List<String>.from((j['entregables'] as List?) ?? const []),
        areaSlug: (j['area_slug'] as String?) ?? '',
        areaNombre: (j['area_nombre'] as String?) ?? '',
        duracionDias: (j['duracion_dias'] as num?)?.toInt() ?? 0,
        presupuestoUsd: (j['presupuesto_usd'] as num?)?.toInt() ?? 0,
        fechaLimite: _parseFechaObligatorio(j['fecha_limite']),
        estado: (j['estado'] as String?) ?? 'borrador',
        cupos: (j['cupos'] as num?)?.toInt() ?? 0,
        habilidades: List<String>.from((j['habilidades'] as List?) ?? const []),
        preguntas: ((j['preguntas'] as List?) ?? const [])
            .map((e) => PreguntaReto.fromJson(e as Map<String, dynamic>))
            .toList(),
        bloqueado: (j['bloqueado'] as bool?) ?? false,
      );
  final String id;
  final String titulo;
  final String descripcion;
  final List<String> entregables;
  final String areaSlug;
  final String areaNombre;
  final int duracionDias;
  final int presupuestoUsd;
  final DateTime fechaLimite;
  final String estado;
  final int cupos;
  final List<String> habilidades;
  final List<PreguntaReto> preguntas;
  final bool bloqueado;

  RetoEditable copyWith({List<PreguntaReto>? preguntas}) => RetoEditable(
        id: id,
        titulo: titulo,
        descripcion: descripcion,
        entregables: entregables,
        areaSlug: areaSlug,
        areaNombre: areaNombre,
        duracionDias: duracionDias,
        presupuestoUsd: presupuestoUsd,
        fechaLimite: fechaLimite,
        estado: estado,
        cupos: cupos,
        habilidades: habilidades,
        preguntas: preguntas ?? this.preguntas,
        bloqueado: bloqueado,
      );

  @override
  List<Object?> get props => [id, estado, bloqueado];
}

/// Estado de edición de un reto (función `estado_edicion_reto`).
///
/// Es la única fuente de verdad sobre qué se puede tocar: el servidor ya
/// aplicó las reglas, la app solo las refleja.
class EstadoEdicionReto extends Equatable {
  const EstadoEdicionReto({
    required this.estado,
    required this.seleccionados,
    required this.enCurso,
    required this.completados,
    required this.postulacionesPendientes,
    required this.postulacionesTotal,
    required this.puedeEliminar,
    required this.puedeCerrar,
    required this.puedeEditar,
    required this.camposBasicosBloqueados,
    required this.entregablesBloqueados,
    required this.preguntasBloqueadas,
    required this.habilidadesBloqueadas,
  });

  factory EstadoEdicionReto.fromJson(Map<String, dynamic> j) =>
      EstadoEdicionReto(
        estado: (j['estado'] as String?) ?? 'borrador',
        seleccionados: (j['seleccionados'] as num?)?.toInt() ?? 0,
        enCurso: (j['en_curso'] as num?)?.toInt() ?? 0,
        completados: (j['completados'] as num?)?.toInt() ?? 0,
        postulacionesPendientes:
            (j['postulaciones_pendientes'] as num?)?.toInt() ?? 0,
        postulacionesTotal: (j['postulaciones_total'] as num?)?.toInt() ?? 0,
        puedeEliminar: (j['puede_eliminar'] as bool?) ?? false,
        puedeCerrar: (j['puede_cerrar'] as bool?) ?? false,
        puedeEditar: (j['puede_editar'] as bool?) ?? false,
        camposBasicosBloqueados:
            (j['campos_basicos_bloqueados'] as bool?) ?? false,
        entregablesBloqueados: (j['entregables_bloqueados'] as bool?) ?? false,
        preguntasBloqueadas: (j['preguntas_bloqueadas'] as bool?) ?? false,
        habilidadesBloqueadas: (j['habilidades_bloqueadas'] as bool?) ?? false,
      );

  final String estado;
  final int seleccionados;
  final int enCurso;
  final int completados;
  final int postulacionesPendientes;
  final int postulacionesTotal;
  final bool puedeEliminar;
  final bool puedeCerrar;
  final bool puedeEditar;

  /// Título, pago, área y duración.
  final bool camposBasicosBloqueados;
  final bool entregablesBloqueados;
  final bool preguntasBloqueadas;
  final bool habilidadesBloqueadas;

  /// Cerrado o completado: nada se edita.
  bool get cerradoOCompletado => estado == 'cerrado' || estado == 'completado';

  @override
  List<Object?> get props => [
        estado,
        puedeEliminar,
        puedeCerrar,
        puedeEditar,
        camposBasicosBloqueados,
        entregablesBloqueados,
        preguntasBloqueadas,
        habilidadesBloqueadas,
      ];
}

/// Resultado de cerrar o eliminar un reto.
///
/// Viaja el CÓDIGO del servidor (no el texto) para que el mensaje se traduzca
/// en un solo lugar y sea igual desde todos los botones.
class ResultadoAccionReto {
  const ResultadoAccionReto._(this.exito, this.codigo);

  const ResultadoAccionReto.ok() : this._(true, null);

  const ResultadoAccionReto.fallo(String codigo) : this._(false, codigo);

  final bool exito;
  final String? codigo;

  static const codigoActividad = 'RETO_CON_ACTIVIDAD';
  static const codigoSinPermiso = 'SIN_PERMISO';
  static const codigoNoEncontrado = 'RETO_NO_ENCONTRADO';
  static const codigoEstadoInvalido = 'ESTADO_INVALIDO';
}

/// Respuesta de un candidato a una pregunta.
class RespuestaPregunta {
  const RespuestaPregunta({
    required this.orden,
    required this.pregunta,
    required this.respuesta,
    this.tipo = TipoPregunta.desarrollo,
    this.acierto,
  });

  factory RespuestaPregunta.fromJson(Map<String, dynamic> j) =>
      RespuestaPregunta(
        orden: (j['orden'] as num?)?.toInt() ?? 0,
        pregunta: (j['pregunta'] as String?) ?? '',
        respuesta: (j['respuesta'] as String?) ?? '',
        tipo: TipoPregunta.desdeCodigo(j['tipo'] as String?),
        acierto: j['acierto'] as bool?,
      );

  final int orden;
  final String pregunta;
  final String respuesta;
  final TipoPregunta tipo;

  /// true/false solo cuando la pregunta tiene clave; null si no aplica.
  final bool? acierto;

  bool get esSeleccion => tipo == TipoPregunta.seleccionSimple;
  bool get esVerdaderoFalso => tipo == TipoPregunta.verdaderoFalso;
  bool get esDesarrollo => tipo == TipoPregunta.desarrollo;
}

/// Candidato a un reto (función `candidatos_reto`).
class Candidato extends Equatable {
  const Candidato({
    required this.postulacionId,
    required this.nombre,
    required this.apellido,
    required this.carnetRegistrado,
    required this.retosCompletados,
    required this.calificacionPromedio,
    required this.estado,
    required this.respuestas,
    required this.creadoEn,
    this.preguntasConClave = 0,
    this.aciertos = 0,
  });

  factory Candidato.fromJson(Map<String, dynamic> j) => Candidato(
        postulacionId: (j['postulacion_id'] as String?) ?? '',
        nombre: (j['estudiante_nombre'] as String?) ?? '',
        apellido: (j['estudiante_apellido'] as String?) ?? '',
        carnetRegistrado: (j['carnet_registrado'] as bool?) ?? false,
        retosCompletados: (j['retos_completados'] as num?)?.toInt() ?? 0,
        calificacionPromedio: (j['calificacion_promedio'] as num?)?.toDouble(),
        estado: (j['estado'] as String?) ?? 'pendiente',
        respuestas: ((j['respuestas'] as List?) ?? const [])
            .map((e) => e is Map<String, dynamic>
                ? RespuestaPregunta.fromJson(e)
                : const RespuestaPregunta(
                    orden: 0, pregunta: '', respuesta: ''))
            .toList(),
        creadoEn: _parseFechaObligatorio(j['creado_en']),
        preguntasConClave: (j['preguntas_con_clave'] as num?)?.toInt() ?? 0,
        aciertos: (j['aciertos'] as num?)?.toInt() ?? 0,
      );
  final String postulacionId;
  final String nombre;
  final String apellido;
  final bool carnetRegistrado;
  final int retosCompletados;
  final double? calificacionPromedio;
  final String estado;
  final List<RespuestaPregunta> respuestas;
  final DateTime creadoEn;

  /// Preguntas con respuesta correcta y cuántas acertó (0 si ninguna tiene
  /// clave).
  final int preguntasConClave;
  final int aciertos;

  String get nombreCompleto =>
      [nombre, apellido].where((s) => s.isNotEmpty).join(' ');

  String get iniciales {
    final n = nombre.isNotEmpty ? nombre[0] : '';
    final a = apellido.isNotEmpty ? apellido[0] : '';
    return '$n$a'.toUpperCase();
  }

  @override
  List<Object?> get props => [postulacionId, estado];
}

/// Estudiante que realiza el reto (función `participantes_reto`).
class Participante extends Equatable {
  const Participante({
    required this.aceptacionId,
    required this.nombre,
    required this.apellido,
    required this.correo,
    required this.estado,
    required this.marcados,
    required this.total,
    this.venceEn,
    this.aceptadoEn,
    this.enviadoEn,
    this.completadoEn,
    required this.entregables,
    required this.itemsMarcados,
    this.entregaEnlace,
    this.entregaNota,
    this.calificacion,
    this.comentarioEvaluacion,
  });

  factory Participante.fromJson(Map<String, dynamic> j) => Participante(
        aceptacionId: (j['aceptacion_id'] as String?) ?? '',
        nombre: (j['estudiante_nombre'] as String?) ?? '',
        apellido: (j['estudiante_apellido'] as String?) ?? '',
        correo: (j['estudiante_correo'] as String?) ?? '',
        estado: (j['estado'] as String?) ?? '',
        marcados: (j['marcados'] as num?)?.toInt() ?? 0,
        total: (j['total'] as num?)?.toInt() ?? 0,
        venceEn: _parseFecha(j['vence_en']),
        aceptadoEn: _parseFecha(j['aceptado_en']),
        enviadoEn: _parseFecha(j['enviado_en']),
        completadoEn: _parseFecha(j['completado_en']),
        entregables: List<String>.from((j['entregables'] as List?) ?? const []),
        itemsMarcados: ((j['items_marcados'] as List?) ?? const [])
            .map((e) => (e as num?)?.toInt() ?? 0)
            .toSet(),
        entregaEnlace: j['entrega_enlace'] as String?,
        entregaNota: j['entrega_nota'] as String?,
        calificacion: (j['calificacion'] as num?)?.toInt(),
        comentarioEvaluacion: j['comentario_evaluacion'] as String?,
      );
  final String aceptacionId;
  final String nombre;
  final String apellido;
  final String correo;
  final String estado;
  final int marcados;
  final int total;
  final DateTime? venceEn;
  final DateTime? aceptadoEn;
  final DateTime? enviadoEn;
  final DateTime? completadoEn;
  final List<String> entregables;
  final Set<int> itemsMarcados;
  final String? entregaEnlace;
  final String? entregaNota;
  final int? calificacion;
  final String? comentarioEvaluacion;

  String get nombreCompleto =>
      [nombre, apellido].where((s) => s.isNotEmpty).join(' ');

  @override
  List<Object?> get props => [aceptacionId, estado];
}

/// Postulación del estudiante (función `mis_postulaciones`).
class Postulacion extends Equatable {
  const Postulacion({
    required this.retoId,
    required this.titulo,
    required this.empresaNombre,
    required this.areaNombre,
    required this.presupuestoUsd,
    required this.estado,
    required this.creadoEn,
  });

  factory Postulacion.fromJson(Map<String, dynamic> j) => Postulacion(
        retoId: (j['reto_id'] as String?) ?? '',
        titulo: (j['titulo'] as String?) ?? 'Sin título',
        empresaNombre: (j['empresa_nombre'] as String?) ?? '',
        areaNombre: (j['area_nombre'] as String?) ?? '',
        presupuestoUsd: (j['presupuesto_usd'] as num?)?.toInt() ?? 0,
        estado: (j['estado'] as String?) ?? '',
        creadoEn: _parseFechaObligatorio(j['creado_en']),
      );
  final String retoId;
  final String titulo;
  final String empresaNombre;
  final String areaNombre;
  final int presupuestoUsd;
  final String estado;
  final DateTime creadoEn;

  @override
  List<Object?> get props => [retoId, estado];
}
