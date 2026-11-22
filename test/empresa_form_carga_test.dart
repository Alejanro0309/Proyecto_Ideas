import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/controllers/providers.dart';
import 'package:unimet_app/models/pregunta_reto.dart';
import 'package:unimet_app/models/reto.dart';
import 'package:unimet_app/models/reto_empresa.dart';
import 'package:unimet_app/repositories/retos_repository.dart';
import 'package:unimet_app/views/empresa/empresa_form_screen.dart';

/// Que no vuelva a pasar: el formulario de edición debe cargar los datos del
/// reto. Antes se llamaba al provider desde `initState`, Riverpod lo rechazaba
/// ("Tried to modify a provider while the widget tree was building") y el
/// formulario salía con los valores por defecto (vacíos), con "Guardar cambios"
/// disponible: guardar eso podía borrar la descripción.
class _RepoFalso implements RetosRepository {
  _RepoFalso({this.reto, this.fallar = false});
  final RetoEditable? reto;
  final bool fallar;

  @override
  Future<RetoEditable?> detalleRetoEmpresa(String retoId) async {
    if (fallar) throw Exception('SIN_PERMISO');
    return reto;
  }

  @override
  Future<List<PreguntaReto>> preguntasRetoEmpresa(String retoId) async =>
      reto?.preguntas ?? const [];

  @override
  Future<EstadoEdicionReto> estadoEdicionReto(String retoId) async =>
      EstadoEdicionReto(
        estado: reto?.estado ?? 'publicado',
        seleccionados: 0,
        enCurso: 0,
        completados: 0,
        postulacionesPendientes: 0,
        postulacionesTotal: 0,
        puedeEliminar: true,
        puedeCerrar: true,
        puedeEditar: true,
        camposBasicosBloqueados: true,
        entregablesBloqueados: false,
        preguntasBloqueadas: false,
        habilidadesBloqueadas: false,
      );

  @override
  Future<List<Area>> getAreas() async => const [
        Area(slug: 'datos', nombre: 'Datos'),
      ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

RetoEditable _reto() => RetoEditable(
      id: 'r1',
      titulo: 'Analisis de ventas en Excel',
      descripcion: 'Limpiar la planilla.',
      entregables: const ['Planilla limpia'],
      areaSlug: 'datos',
      areaNombre: 'Datos',
      duracionDias: 7,
      presupuestoUsd: 100,
      fechaLimite: DateTime.utc(2026, 12, 30),
      estado: 'publicado',
      cupos: 2,
      habilidades: const ['excel'],
      preguntas: const [],
      bloqueado: false,
    );

Future<void> _bombear(WidgetTester tester, RetosRepository repo) async {
  tester.view.physicalSize = const Size(1280, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [retosRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: EmpresaFormScreen(retoId: 'r1')),
    ),
  );
  await tester.pumpAndSettle(const Duration(seconds: 1));
}

void main() {
  testWidgets('Editar un reto: se ven sus datos, no los de un reto nuevo',
      (tester) async {
    await _bombear(tester, _RepoFalso(reto: _reto()));

    expect(find.text('Analisis de ventas en Excel'), findsOneWidget);
    expect(find.text('Limpiar la planilla.'), findsOneWidget);
    expect(find.text('Planilla limpia'), findsWidgets);
    expect(find.text('Sin título'), findsNothing);
  });

  testWidgets('Si la carga falla: error con Reintentar y NO el formulario vacío',
      (tester) async {
    await _bombear(tester, _RepoFalso(fallar: true));

    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('Título'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Guardar cambios'), findsNothing);
  });
}
