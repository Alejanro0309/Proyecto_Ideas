import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/controllers/empresa_retos_controller.dart';
import 'package:unimet_app/core/theme/app_colors.dart';
import 'package:unimet_app/models/reto_empresa.dart';
import 'package:unimet_app/repositories/retos_repository.dart';
import 'package:unimet_app/views/empresa/empresa_retos_screen.dart';

/// Repositorio falso: el controlador falso no llama a ninguna RPC.
class _RepoFalso implements RetosRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

RetoEmpresa _reto({
  String estado = 'publicado',
  int pendientes = 0,
  int enCurso = 0,
  int enRevision = 0,
  int completados = 0,
}) =>
    RetoEmpresa(
      id: 'r1',
      titulo: 'Excel de finanzas',
      areaNombre: 'Datos',
      estado: estado,
      cupos: 3,
      presupuestoUsd: 100,
      duracionDias: 7,
      fechaLimite: DateTime.utc(2026, 12, 30),
      creadoEn: DateTime.utc(2026, 11, 12),
      candidatosPendientes: pendientes,
      enCurso: enCurso,
      enRevision: enRevision,
      completados: completados,
    );

EstadoEdicionReto _estado({
  bool puedeEliminar = true,
  bool puedeCerrar = true,
  int postulaciones = 0,
  int seleccionados = 0,
  int enCurso = 0,
}) =>
    EstadoEdicionReto(
      estado: puedeCerrar ? 'publicado' : 'cerrado',
      seleccionados: seleccionados,
      enCurso: enCurso,
      completados: 0,
      postulacionesPendientes: postulaciones,
      postulacionesTotal: postulaciones,
      puedeEliminar: puedeEliminar,
      puedeCerrar: puedeCerrar,
      puedeEditar: true,
      camposBasicosBloqueados: false,
      entregablesBloqueados: seleccionados > 0,
      preguntasBloqueadas: postulaciones > 0 || seleccionados > 0,
      habilidadesBloqueadas: seleccionados > 0,
    );

class _Controlador extends EmpresaRetosController {
  _Controlador({
    required this.retos,
    this.estado,
    this.cerrarResult = const ResultadoAccionReto.ok(),
    this.eliminarResult = const ResultadoAccionReto.ok(),
  }) : super(_RepoFalso(), 'u1') {
    state = EmpresaState(isLoading: false, retos: retos);
  }

  final List<RetoEmpresa> retos;
  final EstadoEdicionReto? estado;
  final ResultadoAccionReto cerrarResult;
  final ResultadoAccionReto eliminarResult;

  bool cerro = false;
  bool elimino = false;

  @override
  Future<void> cargar({bool silenciosa = false}) async {}

  @override
  Future<EstadoEdicionReto> estadoEdicion(String retoId) async =>
      estado ?? _estado();

  @override
  Future<ResultadoAccionReto> cerrar(String retoId) async {
    cerro = true;
    return cerrarResult;
  }

  @override
  Future<ResultadoAccionReto> eliminar(String retoId) async {
    elimino = true;
    return eliminarResult;
  }
}

Future<_Controlador> _bombear(
  WidgetTester tester, {
  required _Controlador controlador,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        empresaRetosControllerProvider.overrideWith((ref) => controlador),
      ],
      child: const MaterialApp(home: EmpresaRetosScreen()),
    ),
  );
  await tester.pumpAndSettle(const Duration(seconds: 1));
  return controlador;
}

Future<void> _abrirMenu(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.more_vert));
  await tester.pumpAndSettle(const Duration(seconds: 1));
}

void main() {
  testWidgets('Menú: Eliminar siempre disponible y en rojo', (tester) async {
    await _bombear(tester, controlador: _Controlador(retos: [_reto()]));
    await _abrirMenu(tester);

    expect(find.text('Editar'), findsOneWidget);
    expect(find.text('Cerrar'), findsOneWidget);
    expect(find.text('Eliminar'), findsOneWidget);

    final texto = tester
        .widgetList<Text>(find.byType(Text))
        .firstWhere((t) => t.data == 'Eliminar');
    expect(texto.style?.color, AppColors.error);
  });

  testWidgets('Eliminar con postulaciones: dice cuántas hay y borra',
      (tester) async {
    final controlador = await _bombear(
      tester,
      controlador: _Controlador(
        retos: [_reto(pendientes: 2)],
        estado: _estado(postulaciones: 2),
      ),
    );
    await _abrirMenu(tester);
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Tiene 2 postulaciones sin aceptar'),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(controlador.elimino, isTrue);
    expect(find.text('Reto eliminado'), findsOneWidget);
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      const Color(0xFF15803D),
    );
  });

  testWidgets('Con estudiante seleccionado: aviso rojo y no se borra',
      (tester) async {
    final controlador = await _bombear(
      tester,
      controlador: _Controlador(
        retos: [_reto(enCurso: 1)],
        estado: _estado(puedeEliminar: false, seleccionados: 1, enCurso: 1),
      ),
    );
    await _abrirMenu(tester);
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('ya tiene un estudiante seleccionado'),
      findsOneWidget,
    );
    expect(find.text('Entendido'), findsOneWidget);
    expect(find.text('Cerrar reto'), findsOneWidget);

    await tester.tap(find.text('Cerrar reto'));
    await tester.pumpAndSettle();
    // El aviso cierra y aparece el diálogo de cerrar.
    expect(find.text('¿Cerrar este reto?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Cerrar'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(controlador.elimino, isFalse);
    expect(controlador.cerro, isTrue);
    expect(find.text('Reto cerrado'), findsOneWidget);
  });

  testWidgets('Reto cerrado: el menú oculta Editar y Cerrar', (tester) async {
    await _bombear(
      tester,
      controlador: _Controlador(retos: [_reto(estado: 'cerrado')]),
    );
    await _abrirMenu(tester);

    expect(find.text('Editar'), findsNothing);
    expect(find.text('Cerrar'), findsNothing);
    expect(find.text('Eliminar'), findsOneWidget);
  });

  testWidgets('Cerrar desde el menú: diálogo y mensaje verde', (tester) async {
    final controlador = await _bombear(
      tester,
      controlador: _Controlador(retos: [_reto()]),
    );
    await _abrirMenu(tester);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    expect(find.text('¿Cerrar este reto?'), findsOneWidget);
    expect(
      find.textContaining('Dejará de recibir postulaciones'),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Cerrar'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(controlador.cerro, isTrue);
    expect(find.text('Reto cerrado'), findsOneWidget);
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      const Color(0xFF15803D),
    );
  });

  testWidgets('El menú de 3 puntos se ve completo a 360 px', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _bombear(tester, controlador: _Controlador(retos: [_reto()]));
    await _abrirMenu(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Editar'), findsOneWidget);
    expect(find.text('Cerrar'), findsOneWidget);
    expect(find.text('Eliminar'), findsOneWidget);
  });

  testWidgets('ESTADO_INVALIDO al cerrar: "ya estaba cerrado" en rojo',
      (tester) async {
    await _bombear(
      tester,
      controlador: _Controlador(
        retos: [_reto()],
        cerrarResult: const ResultadoAccionReto.fallo('ESTADO_INVALIDO'),
      ),
    );
    await _abrirMenu(tester);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cerrar'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.text('Este reto ya estaba cerrado.'), findsOneWidget);
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      const Color(0xFFB91C1C),
    );
  });
}
