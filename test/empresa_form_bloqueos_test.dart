import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/controllers/providers.dart';
import 'package:unimet_app/controllers/reto_form_controller.dart';
import 'package:unimet_app/models/pregunta_reto.dart';
import 'package:unimet_app/models/reto.dart';
import 'package:unimet_app/models/reto_empresa.dart';
import 'package:unimet_app/repositories/retos_repository.dart';
import 'package:unimet_app/views/empresa/empresa_form_screen.dart';

class _RepoFalso implements RetosRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

RetoEditable _retoEditable({String estado = 'publicado', int cupos = 2}) =>
    RetoEditable(
      id: 'r1',
      titulo: 'Análisis de ventas en Excel',
      descripcion: 'Limpiar y analizar la planilla de ventas.',
      entregables: const ['Planilla limpia', 'Informe'],
      areaSlug: 'datos',
      areaNombre: 'Datos',
      duracionDias: 7,
      presupuestoUsd: 100,
      fechaLimite: DateTime.utc(2026, 12, 30),
      estado: estado,
      cupos: cupos,
      habilidades: const ['excel'],
      preguntas: const [
        PreguntaReto(
          orden: 1,
          tipo: TipoPregunta.seleccionSimple,
          enunciado: '¿Cuánta experiencia tienes con Excel?',
          opciones: ['Ninguna', 'Básica', 'Avanzada'],
        ),
        PreguntaReto(
          orden: 2,
          tipo: TipoPregunta.seleccionSimple,
          enunciado: '¿Cuántas horas por día puedes dedicarle?',
          opciones: ['1 a 2', '3 a 4'],
        ),
        PreguntaReto(
          orden: 3,
          tipo: TipoPregunta.desarrollo,
          enunciado: '¿Cómo abordarías este reto?',
        ),
      ],
      bloqueado: false,
    );

EstadoEdicionReto _estadoEdicion({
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
      puedeEditar: estado != 'cerrado' && estado != 'completado',
      camposBasicosBloqueados: basicos,
      entregablesBloqueados: entregables,
      preguntasBloqueadas: preguntas,
      habilidadesBloqueadas: habilidades,
    );

class _FormFalso extends RetoFormController {
  _FormFalso(this.reto, this.estadoEdicion)
      : super(_RepoFalso(), reto.id);

  final RetoEditable reto;
  final EstadoEdicionReto? estadoEdicion;
  Map<String, dynamic>? ultimosDatos;

  @override
  Future<RetoEditable?> cargar() async {
    // El state no se puede cambiar mientras el árbol construye: se retrasa un
    // frame (el controlador real lo hace desde su constructor).
    await Future<void>.delayed(Duration.zero);
    state = RetoFormState(
      isLoading: false,
      modoBloqueado: reto.bloqueado,
      estadoEdicion: estadoEdicion,
    );
    return reto;
  }

  @override
  Future<String?> guardar(
    Map<String, dynamic> datos, {
    required bool publicar,
  }) async {
    ultimosDatos = datos;
    return null;
  }
}

Future<_FormFalso> _bombear(
  WidgetTester tester, {
  required _FormFalso controlador,
  String ubicacionInicial = '/',
}) async {
  final router = GoRouter(
    initialLocation: ubicacionInicial,
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: EmpresaFormScreen(retoId: controlador.reto.id),
        ),
      ),
      GoRoute(
        path: '/empresa/retos',
        builder: (context, state) => const Scaffold(body: Text('MIS RETOS')),
      ),
    ],
  );

  tester.view.physicalSize = const Size(1280, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        areasProvider.overrideWith((ref) async => const [
              Area(slug: 'datos', nombre: 'Datos'),
              Area(slug: 'desarrollo', nombre: 'Desarrollo'),
            ]),
        retoFormControllerProvider
            .overrideWith((ref, retoId) => controlador),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle(const Duration(seconds: 1));
  return controlador;
}

void main() {
  testWidgets('Reto publicado: título y pago bloqueados con candado',
      (tester) async {
    await _bombear(
      tester,
      controlador: _FormFalso(
        _retoEditable(),
        _estadoEdicion(),
      ),
    );

    expect(find.text('No se puede cambiar después de publicar'), findsWidgets);
    expect(find.byIcon(Icons.lock_outline), findsWidgets);
    expect(find.widgetWithText(FilledButton, 'Guardar cambios'), findsOneWidget);
    // El aviso de la descripción.
    expect(
      find.textContaining('los estudiantes verán el texto nuevo'),
      findsOneWidget,
    );
  });

  testWidgets('Al guardar se envía SOLO lo editable y cambiado', (tester) async {
    final controlador = await _bombear(
      tester,
      controlador: _FormFalso(_retoEditable(), _estadoEdicion()),
    );

    // Cambia solo la descripción (el título está bloqueado en un publicado).
    await tester.enterText(
      find.byKey(const Key('campo-descripcion')),
      'Descripcion nueva',
    );
    await tester.pump();

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Guardar cambios'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar cambios'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    final datos = controlador.ultimosDatos;
    expect(datos, isNotNull);
    expect(datos!.containsKey('titulo'), isFalse,
        reason: 'El título está bloqueado en un reto publicado.');
    expect(datos.containsKey('presupuesto_usd'), isFalse);
    expect(datos.containsKey('area_slug'), isFalse);
    expect(datos.containsKey('duracion_dias'), isFalse);
    expect(datos.containsKey('descripcion'), isTrue);
    expect(datos.containsKey('fecha_limite'), isFalse,
        reason: 'No cambió: no debe enviarse.');
    expect(datos.containsKey('cupos'), isFalse,
        reason: 'No cambió: no debe enviarse.');
    expect(find.text('Cambios guardados'), findsOneWidget);
  });

  testWidgets('Sin cambios, "Guardar cambios" está deshabilitado',
      (tester) async {
    await _bombear(
      tester,
      controlador: _FormFalso(_retoEditable(), _estadoEdicion()),
    );

    final boton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Guardar cambios'),
    );
    expect(boton.onPressed, isNull, reason: 'No hay cambios que guardar.');
  });

  testWidgets('Con postulaciones: las preguntas quedan en solo lectura',
      (tester) async {
    final controlador = await _bombear(
      tester,
      controlador: _FormFalso(
        _retoEditable(),
        _estadoEdicion(preguntas: true, postulaciones: 2),
      ),
    );

    expect(
      find.textContaining('Ya hay postulaciones: las preguntas no se pueden'),
      findsWidgets,
    );

    await tester.enterText(
      find.byKey(const Key('campo-descripcion')),
      'Descripcion nueva',
    );
    await tester.pump();

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Guardar cambios'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar cambios'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(controlador.ultimosDatos!.containsKey('preguntas'), isFalse,
        reason: 'Las preguntas no deben enviarse si hay postulaciones.');
  });

  testWidgets('Con estudiante seleccionado: habilidades y entregables fijos',
      (tester) async {
    final controlador = await _bombear(
      tester,
      controlador: _FormFalso(
        _retoEditable(),
        _estadoEdicion(
          habilidades: true,
          entregables: true,
          preguntas: true,
          seleccionados: 1,
        ),
      ),
    );

    expect(
      find.textContaining('ya tiene estudiantes seleccionados'),
      findsWidgets,
    );

    await tester.enterText(
      find.byKey(const Key('campo-descripcion')),
      'Descripcion nueva',
    );
    await tester.pump();

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Guardar cambios'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar cambios'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    final datos = controlador.ultimosDatos!;
    expect(datos.containsKey('descripcion'), isTrue);
    expect(datos.containsKey('habilidades'), isFalse);
    expect(datos.containsKey('entregables'), isFalse);
    expect(datos.containsKey('preguntas'), isFalse);
  });

  testWidgets('Cupos por debajo de los seleccionados: error JUNTO al campo',
      (tester) async {
    await _bombear(
      tester,
      controlador: _FormFalso(
        _retoEditable(cupos: 1),
        _estadoEdicion(
          seleccionados: 2,
          habilidades: true,
          entregables: true,
          preguntas: true,
        ),
      ),
    );

    expect(
      find.textContaining('Los cupos no pueden ser menos'),
      findsOneWidget,
      reason: 'El error debe verse junto al campo, no solo en una barra.',
    );
  });

  testWidgets('Reto cerrado: no se ofrece el formulario', (tester) async {
    await _bombear(
      tester,
      controlador: _FormFalso(
        _retoEditable(estado: 'cerrado'),
        _estadoEdicion(estado: 'cerrado'),
      ),
    );

    expect(
      find.text('Este reto está cerrado y no se puede editar.'),
      findsOneWidget,
    );
    expect(find.text('Título'), findsNothing);
  });
}
