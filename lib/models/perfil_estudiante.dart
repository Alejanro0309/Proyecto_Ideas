import 'package:equatable/equatable.dart';

/// Disponibilidad horaria. El `codigo` es el que entiende el servidor.
enum Disponibilidad {
  menos5('menos_5', 'Menos de 5 horas por semana'),
  cincoDiez('5_10', '5 a 10 horas por semana'),
  diezVeinte('10_20', '10 a 20 horas por semana'),
  mas20('mas_20', 'Más de 20 horas por semana');

  const Disponibilidad(this.codigo, this.etiqueta);

  final String codigo;
  final String etiqueta;

  /// Devuelve la opción del servidor o null si el código no es válido.
  static Disponibilidad? desdeCodigo(String? codigo) {
    if (codigo == null) return null;
    for (final d in Disponibilidad.values) {
      if (d.codigo == codigo) return d;
    }
    return null;
  }
}

/// Carrera del catálogo público `carreras`.
///
/// La opción "Otra" se agrega siempre al final y usa `id = -1` (centinela):
/// el servidor la valida por su nombre, no por un id.
class Carrera extends Equatable {
  const Carrera({required this.id, required this.nombre});

  static const Carrera otra = Carrera(id: -1, nombre: 'Otra');

  final int id;
  final String nombre;

  bool get esOtra => id == otra.id;

  factory Carrera.fromJson(Map<String, dynamic> json) => Carrera(
        id: (json['id'] as num?)?.toInt() ?? -1,
        nombre: (json['nombre'] ?? '') as String,
      );

  @override
  List<Object?> get props => [id, nombre];
}

/// Habilidad del catálogo, con el `id` numérico que pide `guardar_onboarding`.
class HabilidadPerfil extends Equatable {
  const HabilidadPerfil({required this.id, required this.nombre});

  final int id;
  final String nombre;

  factory HabilidadPerfil.fromJson(Map<String, dynamic> json) =>
      HabilidadPerfil(
        id: (json['id'] as num?)?.toInt() ?? -1,
        nombre: (json['nombre'] ?? '') as String,
      );

  @override
  List<Object?> get props => [id, nombre];
}

/// Perfil del estudiante, tal como lo devuelve `mi_perfil_estudiante()`.
///
/// Todos los campos opcionales toleran null y claves ausentes: el JSON del
/// servidor puede no incluirlos.
class PerfilEstudiante extends Equatable {
  const PerfilEstudiante({
    required this.correo,
    this.nombre,
    this.universidad = 'Universidad Metropolitana',
    this.telefono,
    this.carrera,
    this.trimestre,
    this.ciudad,
    this.disponibilidad,
    this.bio,
    this.linkedinUrl,
    this.portafolioUrl,
    this.fechaNacimiento,
    this.edad,
    this.carnetRegistrado = false,
    this.verificado = false,
    this.onboardingCompletado = false,
    this.progreso = 0,
    this.habilidades = const [],
  });

  final String correo;
  final String? nombre;
  final String universidad;
  final String? telefono;
  final String? carrera;

  /// Trimestre (0 a 14). Es int, no String.
  final int? trimestre;
  final String? ciudad;
  final String? disponibilidad;
  final String? bio;

  /// La base de datos ya no guarda LinkedIn (se quitó a petición del dueño),
  /// así que siempre llega null. Se mantiene en el modelo para no romper el
  /// contrato del documento y poder reactivarlo añadiendo la columna.
  final String? linkedinUrl;

  final String? portafolioUrl;
  final DateTime? fechaNacimiento;

  /// La calcula el servidor en la consulta; nunca se guarda.
  final int? edad;

  final bool carnetRegistrado;
  final bool verificado;
  final bool onboardingCompletado;

  /// 0 a 100, calculado por `perfil_progreso()`.
  final int progreso;

  final List<HabilidadPerfil> habilidades;

  factory PerfilEstudiante.fromJson(Map<String, dynamic> json) {
    final habilidadesCrudas = json['habilidades'];
    return PerfilEstudiante(
      correo: (json['correo'] ?? '') as String,
      nombre: (json['nombre'] as String?)?.trim(),
      universidad:
          (json['universidad'] as String?) ?? 'Universidad Metropolitana',
      telefono: _texto(json['telefono']),
      carrera: _texto(json['carrera']),
      trimestre: _entero(json['trimestre']),
      ciudad: _texto(json['ciudad']),
      disponibilidad: _texto(json['disponibilidad']),
      bio: _texto(json['bio']),
      linkedinUrl: _texto(json['linkedin_url']),
      portafolioUrl: _texto(json['portafolio_url']),
      fechaNacimiento: _fecha(json['fecha_nacimiento']),
      edad: _entero(json['edad']),
      carnetRegistrado: json['carnet_registrado'] == true,
      verificado: json['verificado'] == true,
      onboardingCompletado: json['onboarding_completado'] == true,
      progreso: _entero(json['progreso']) ?? 0,
      habilidades: [
        if (habilidadesCrudas is List)
          for (final h in habilidadesCrudas)
            HabilidadPerfil.fromJson(Map<String, dynamic>.from(h as Map)),
      ],
    );
  }

  static String? _texto(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  static int? _entero(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString());
  }

  static DateTime? _fecha(dynamic v) {
    if (v == null) return null;
    final s = v.toString();
    if (s.isEmpty) return null;
    return DateTime.tryParse(s);
  }

  /// Los 9 datos que calcula el servidor, para el mensaje "Te falta: ...".
  List<String> get datosPendientes {
    final faltan = <String>[];
    if ((nombre ?? '').trim().length < 3) faltan.add('nombre');
    if (carrera == null || carrera!.isEmpty) faltan.add('carrera');
    if (trimestre == null) faltan.add('trimestre');
    if (ciudad == null || ciudad!.isEmpty) faltan.add('ciudad');
    if (telefono == null || telefono!.isEmpty) faltan.add('teléfono');
    if (habilidades.isEmpty) faltan.add('habilidades');
    if (disponibilidad == null) faltan.add('disponibilidad');
    if ((bio ?? '').trim().length < 20) faltan.add('descripción');
    if (fechaNacimiento == null) faltan.add('fecha de nacimiento');
    return faltan;
  }

  /// Etiqueta de la disponibilidad guardada (o null).
  String? get etiquetaDisponibilidad =>
      Disponibilidad.desdeCodigo(disponibilidad)?.etiqueta;

  PerfilEstudiante copyWith({
    String? correo,
    String? nombre,
    String? universidad,
    String? telefono,
    String? carrera,
    int? trimestre,
    bool limpiarTrimestre = false,
    String? ciudad,
    String? disponibilidad,
    bool limpiarDisponibilidad = false,
    String? bio,
    String? linkedinUrl,
    String? portafolioUrl,
    DateTime? fechaNacimiento,
    bool limpiarFecha = false,
    int? edad,
    bool? carnetRegistrado,
    bool? verificado,
    bool? onboardingCompletado,
    int? progreso,
    List<HabilidadPerfil>? habilidades,
  }) {
    return PerfilEstudiante(
      correo: correo ?? this.correo,
      nombre: nombre ?? this.nombre,
      universidad: universidad ?? this.universidad,
      telefono: telefono ?? this.telefono,
      carrera: carrera ?? this.carrera,
      trimestre: limpiarTrimestre ? null : (trimestre ?? this.trimestre),
      ciudad: ciudad ?? this.ciudad,
      disponibilidad: limpiarDisponibilidad
          ? null
          : (disponibilidad ?? this.disponibilidad),
      bio: bio ?? this.bio,
      linkedinUrl: linkedinUrl ?? this.linkedinUrl,
      portafolioUrl: portafolioUrl ?? this.portafolioUrl,
      fechaNacimiento:
          limpiarFecha ? null : (fechaNacimiento ?? this.fechaNacimiento),
      edad: edad ?? this.edad,
      carnetRegistrado: carnetRegistrado ?? this.carnetRegistrado,
      verificado: verificado ?? this.verificado,
      onboardingCompletado: onboardingCompletado ?? this.onboardingCompletado,
      progreso: progreso ?? this.progreso,
      habilidades: habilidades ?? this.habilidades,
    );
  }

  @override
  List<Object?> get props => [
        correo,
        nombre,
        universidad,
        telefono,
        carrera,
        trimestre,
        ciudad,
        disponibilidad,
        bio,
        linkedinUrl,
        portafolioUrl,
        fechaNacimiento,
        edad,
        carnetRegistrado,
        verificado,
        onboardingCompletado,
        progreso,
        habilidades,
      ];
}
