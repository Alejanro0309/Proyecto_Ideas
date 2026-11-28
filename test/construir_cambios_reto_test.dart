import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/models/pregunta_reto.dart';
import 'package:unimet_app/models/reto_empresa.dart';
import 'package:unimet_app/utils/construir_cambios_reto.dart';

RetoEditable _original({String estado = 'publicado'}) => RetoEditable(
      id: 'r1',
      titulo: 'Reto de 11 dias',
      descripcion: 'Descripcion original',
      entregables: const ['Planilla', 'Informe'],
      areaSlug: 'datos',
      areaNombre: 'Datos',
      duracionDias: 11,
      presupuestoUsd: 100,
      fechaLimite: DateTime.utc(2026, 12, 31),
      estado: estado,
      cupos: 2,
      habilidades: const ['excel'],
      preguntas: const [],
      bloqueado: false,
    );

RetoFormulario _formulario({
  String titulo = 'Reto de 11 dias',
  String descripcion = 'Descripcion original',
  String? areaSlug = 'datos',
  int duracion = 11,
  int pago = 100,
  DateTime? fecha,
  int cupos = 2,
  List<String> habilidades = const ['excel'],
  List<String> entregables = const ['Planilla', 'Informe'],
  List<PreguntaReto> preguntas = const [],
  bool publicar = false,
}) =>
    RetoFormulario(
      titulo: titulo,
      descripcion: descripcion,
      areaSlug: areaSlug,
      duracionDias: duracion,
      presupuestoUsd: pago,
      fechaLimite: fecha ?? DateTime.utc(2026, 12, 31),
      cupos: cupos,
      habilidades: habilidades,
      entregables: entregables,
      preguntas: preguntas,
      publicar: publicar,
    );

EstadoEdicionReto _estado({
  bool basicos = true,
  bool habilidades = false,
  bool entregables = false,
  bool preguntas = false,
  int seleccionados = 0,
  int postulaciones = 0,
  String estado = 'publicado',
}) =>
    EstadoEdicionReto(
      estado: estado,
      seleccionados: seleccionados,
      enCurso: seleccionados,
      completados: 0,
      postulacionesPendientes: postulaciones,
      postulacionesTotal: postulaciones,
      puedeEliminar: seleccionados == 0,
      puedeCerrar: estado != 'cerrado',
      puedeEditar: true,
      camposBasicosBloqueados: basicos,
      entregablesBloqueados: entregables,
      preguntasBloqueadas: preguntas,
      habilidadesBloqueadas: habilidades,
    );

void main() {
  test('Publicado: cambiar solo cupos no envía el título', () {
    final datos = construirCambiosReto(
      original: _original(),
      form: _formulario(cupos: 3),
      estado: _estado(),
    );
    expect(datos, {'cupos': 3});
    expect(datos.containsKey('titulo'), isFalse,
        reason: 'El título está bloqueado en un reto publicado.');
  });

  test('Publicado: cambiar solo entregables no envía el título ni los demás', () {
    final datos = construirCambiosReto(
      original: _original(),
      form: _formulario(entregables: const ['Planilla', 'Informe', 'Grafico']),
      estado: _estado(),
    );
    expect(datos.keys, {'entregables'});
  });

  test('Publicado: cupos + entregables + descripción', () {
    final datos = construirCambiosReto(
      original: _original(),
      form: _formulario(
        cupos: 4,
        entregables: const ['Planilla'],
        descripcion: 'Texto nuevo',
      ),
      estado: _estado(),
    );
    expect(datos.keys, {'descripcion', 'cupos', 'entregables'});
  });

  test('Publicado sin cambios: envía vacío (para deshabilitar Guardar)', () {
    final datos = construirCambiosReto(
      original: _original(),
      form: _formulario(),
      estado: _estado(),
    );
    expect(datos, isEmpty);
  });

  test('Borrador: se envían todos los campos', () {
    final datos = construirCambiosReto(
      original: _original(estado: 'borrador'),
      form: _formulario(),
      estado: _estado(basicos: false, estado: 'borrador'),
    );
    expect(datos.keys, containsAll(<String>[
      'titulo',
      'area_slug',
      'duracion_dias',
      'presupuesto_usd',
      'descripcion',
      'fecha_limite',
      'cupos',
      'habilidades',
      'entregables',
    ]));
  });

  test('Con postulaciones: no se envían las preguntas', () {
    final datos = construirCambiosReto(
      original: _original(),
      form: _formulario(
        preguntas: const [
          PreguntaReto(
            orden: 1,
            tipo: TipoPregunta.desarrollo,
            enunciado: 'Nueva pregunta de desarrollo',
          ),
        ],
      ),
      estado: _estado(preguntas: true, postulaciones: 2),
    );
    expect(datos.containsKey('preguntas'), isFalse);
  });

  test('Con estudiante seleccionado: solo descripción, fecha y cupos', () {
    final datos = construirCambiosReto(
      original: _original(),
      form: _formulario(
        descripcion: 'Nueva',
        cupos: 3,
        habilidades: const ['excel', 'python'],
        entregables: const ['Otro'],
        preguntas: const [
          PreguntaReto(
            orden: 1,
            tipo: TipoPregunta.desarrollo,
            enunciado: 'Pregunta nueva',
          ),
        ],
      ),
      estado: _estado(
        habilidades: true,
        entregables: true,
        preguntas: true,
        seleccionados: 1,
      ),
    );
    expect(datos.keys, {'descripcion', 'cupos'});
  });
}
