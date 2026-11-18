import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/core/utils/preguntas_validador.dart';
import 'package:unimet_app/controllers/providers.dart';
import 'package:unimet_app/models/pregunta_reto.dart';
import 'package:unimet_app/models/pregunta_sugerida.dart';
import 'package:unimet_app/views/empresa/widgets/pregunta_reto_card.dart';
import 'package:unimet_app/views/empresa/widgets/preguntas_sugeridas_sheet.dart';
import 'package:unimet_app/views/retos/widgets/formulario_postulacion.dart';

PreguntaSugerida _s(
  int id,
  TipoPregunta tipo,
  String enunciado, {
  List<String> opciones = const [],
  String? correcta,
  String categoria = 'General',
  String? areaSlug,
  int orden = 1,
}) =>
    PreguntaSugerida(
      id: id,
      tipo: tipo,
      enunciado: enunciado,
      opciones: opciones,
      correcta: correcta,
      categoria: categoria,
      areaSlug: areaSlug,
      orden: orden,
    );

final _sugeridas = [
  _s(1, TipoPregunta.seleccionSimple,
      '¿Cuánta experiencia tienes con las herramientas de este reto?',
      opciones: ['Ninguna', 'Básica', 'Intermedia'], orden: 2),
  _s(2, TipoPregunta.seleccionSimple,
      '¿Cuántas horas por día puedes dedicarle?',
      opciones: ['Menos de 1', '1 a 2', 'Más de 4'], orden: 3),
  _s(3, TipoPregunta.desarrollo,
      'En pocas palabras, ¿cómo abordarías este reto?',
      orden: 1),
  _s(4, TipoPregunta.verdaderoFalso, '¿El Excel usa tablas dinámicas?',
      correcta: 'Verdadero', areaSlug: 'datos', categoria: 'Datos', orden: 4),
  _s(5, TipoPregunta.seleccionSimple,
      '¿Qué función usarías para buscar un valor?',
      opciones: ['BUSCARV', 'SUMAR', 'PROMEDIO'],
      correcta: 'BUSCARV',
      areaSlug: 'datos',
      categoria: 'Datos',
      orden: 5),
  _s(6, TipoPregunta.desarrollo, '¿Cómo diseñarías una landing page?',
      areaSlug: 'diseno', categoria: 'Diseño', orden: 6),
];

void main() {
  group('TipoPregunta', () {
    test('acepta los nombres viejos', () {
      expect(TipoPregunta.desdeCodigo('opcion'), TipoPregunta.seleccionSimple);
      expect(TipoPregunta.desdeCodigo('texto'), TipoPregunta.desarrollo);
      expect(TipoPregunta.desdeCodigo('seleccion_simple'),
          TipoPregunta.seleccionSimple);
      expect(TipoPregunta.desdeCodigo('verdadero_falso'),
          TipoPregunta.verdaderoFalso);
      expect(TipoPregunta.desdeCodigo('desarrollo'), TipoPregunta.desarrollo);
      expect(TipoPregunta.desdeCodigo('raro'), TipoPregunta.seleccionSimple);
    });

    test('códigos exactos del servidor', () {
      expect(TipoPregunta.seleccionSimple.codigo, 'seleccion_simple');
      expect(TipoPregunta.verdaderoFalso.codigo, 'verdadero_falso');
      expect(TipoPregunta.desarrollo.codigo, 'desarrollo');
    });
  });

  group('PreguntaReto', () {
    test('toJson envía tipo, enunciado, opciones y correcta', () {
      final p = PreguntaReto(
        orden: 1,
        tipo: TipoPregunta.seleccionSimple,
        enunciado: '¿Qué sabes?',
        opciones: const ['Poco', 'Mucho'],
        correcta: 'Mucho',
      );
      expect(p.toJson(), {
        'tipo': 'seleccion_simple',
        'enunciado': '¿Qué sabes?',
        'opciones': ['Poco', 'Mucho'],
        'correcta': 'Mucho',
      });
    });

    test('el desarrollo no envía opciones ni correcta', () {
      final p = PreguntaReto(
        orden: 3,
        tipo: TipoPregunta.desarrollo,
        enunciado: 'Cuéntanos tu idea',
      );
      expect(p.toJson(), {
        'tipo': 'desarrollo',
        'enunciado': 'Cuéntanos tu idea',
      });
    });

    test('tolera null en el json', () {
      final p = PreguntaReto.fromJson(const {
        'tipo': null,
        'enunciado': null,
        'opciones': null,
        'correcta': null,
      });
      expect(p.orden, 0);
      expect(p.enunciado, '');
      expect(p.opciones, isEmpty);
      expect(p.correcta, isNull);
      expect(p.tipo, TipoPregunta.seleccionSimple);
    });

    test('PreguntaSugerida.asPregunta copia tipo, opciones y correcta', () {
      final s =
          _s(7, TipoPregunta.verdaderoFalso, '¿Cierto?', correcta: 'Verdadero');
      final p = s.comoPregunta(2);
      expect(p.orden, 2);
      expect(p.tipo, TipoPregunta.verdaderoFalso);
      expect(p.correcta, 'Verdadero');
    });
  });

  group('PreguntasValidador', () {
    test('enunciado de 5 a 250', () {
      expect(PreguntasValidador.enunciado('Hola'), isNotNull);
      expect(PreguntasValidador.enunciado('Hola, ¿qué tal?'), isNull);
      expect(
        PreguntasValidador.enunciado('a' * 251),
        isNotNull,
      );
    });

    test('selección simple: 2 a 6 opciones distintas y hasta 80', () {
      final ok = PreguntaReto(
        orden: 1,
        tipo: TipoPregunta.seleccionSimple,
        enunciado: '¿Qué sabes?',
        opciones: const ['A', 'B', 'C'],
      );
      expect(PreguntasValidador.opciones(ok), isNull);

      final una = PreguntaReto(
        orden: 1,
        tipo: TipoPregunta.seleccionSimple,
        enunciado: '¿Qué sabes?',
        opciones: const ['A'],
      );
      expect(PreguntasValidador.opciones(una), isNotNull);

      final siete = PreguntaReto(
        orden: 1,
        tipo: TipoPregunta.seleccionSimple,
        enunciado: '¿Qué sabes?',
        opciones: const ['A', 'B', 'C', 'D', 'E', 'F', 'G'],
      );
      expect(PreguntasValidador.opciones(siete), isNotNull);

      final repetidas = PreguntaReto(
        orden: 1,
        tipo: TipoPregunta.seleccionSimple,
        enunciado: '¿Qué sabes?',
        opciones: const ['A', 'a'],
      );
      expect(PreguntasValidador.opciones(repetidas), isNotNull);

      final largas = PreguntaReto(
        orden: 1,
        tipo: TipoPregunta.seleccionSimple,
        enunciado: '¿Qué sabes?',
        opciones: ['a' * 81, 'B'],
      );
      expect(PreguntasValidador.opciones(largas), isNotNull);
    });

    test('la correcta debe ser una de las opciones', () {
      final bien = PreguntaReto(
        orden: 1,
        tipo: TipoPregunta.seleccionSimple,
        enunciado: '¿Qué sabes?',
        opciones: const ['A', 'B'],
        correcta: 'B',
      );
      expect(PreguntasValidador.correcta(bien), isNull);

      final mal = PreguntaReto(
        orden: 1,
        tipo: TipoPregunta.seleccionSimple,
        enunciado: '¿Qué sabes?',
        opciones: const ['A', 'B'],
        correcta: 'C',
      );
      expect(PreguntasValidador.correcta(mal), isNotNull);
    });

    test('verdadero/falso acepta Verdadero o Falso', () {
      final bien = PreguntaReto(
        orden: 1,
        tipo: TipoPregunta.verdaderoFalso,
        enunciado: '¿Cierto?',
        correcta: 'Falso',
      );
      expect(PreguntasValidador.correcta(bien), isNull);
      final mal = PreguntaReto(
        orden: 1,
        tipo: TipoPregunta.verdaderoFalso,
        enunciado: '¿Cierto?',
        correcta: 'Sí',
      );
      expect(PreguntasValidador.correcta(mal), isNotNull);
    });

    test('desarrollo no tiene correcta y exige 10 a 1000 en la respuesta', () {
      final p = PreguntaReto(
        orden: 1,
        tipo: TipoPregunta.desarrollo,
        enunciado: 'Cuéntanos tu idea',
      );
      expect(PreguntasValidador.correcta(p), isNull);
      expect(PreguntasValidador.respuesta(p, 'corta'), isNotNull);
      expect(PreguntasValidador.respuesta(p, 'a' * 10), isNull);
      expect(PreguntasValidador.respuesta(p, 'a' * 1001), isNotNull);
    });

    test('estanCompletas: las 3 válidas', () {
      final llenas = [
        PreguntaReto(
            orden: 1,
            tipo: TipoPregunta.seleccionSimple,
            enunciado: '¿Qué sabes?',
            opciones: const ['A', 'B']),
        PreguntaReto(
            orden: 2,
            tipo: TipoPregunta.verdaderoFalso,
            enunciado: '¿Cierto?',
            correcta: 'Verdadero'),
        PreguntaReto(
            orden: 3,
            tipo: TipoPregunta.desarrollo,
            enunciado: 'Cuéntanos tu idea'),
      ];
      expect(PreguntasValidador.estanCompletas(llenas), isTrue);
      expect(
        PreguntasValidador.estanCompletas(llenas.sublist(0, 2)),
        isFalse,
      );
      expect(
        PreguntasValidador.estanCompletas([
          ...llenas.sublist(0, 2),
          llenas[2].copyWith(enunciado: 'Cort'),
        ]),
        isFalse,
      );
    });
  });

  group('PreguntaRetoCard', () {
    Future<ValueNotifier<PreguntaReto>> pumpCard(
        WidgetTester tester, PreguntaReto inicial) async {
      final nota = ValueNotifier(inicial);
      await tester.pumpWidget(
        ValueListenableBuilder<PreguntaReto>(
          valueListenable: nota,
          builder: (context, p, _) => MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: PreguntaRetoCard(
                  pregunta: p,
                  onChanged: (np) => nota.value = np,
                  onElegirSugerida: () {},
                ),
              ),
            ),
          ),
        ),
      );
      return nota;
    }

    testWidgets('muestra los 3 tipos y permite elegir', (tester) async {
      final nota = await pumpCard(
        tester,
        const PreguntaReto(
          orden: 1,
          tipo: TipoPregunta.seleccionSimple,
          enunciado: '',
          opciones: ['', ''],
        ),
      );
      expect(find.text('Pregunta 1'), findsOneWidget);
      expect(find.text('Selección simple'), findsOneWidget);
      expect(find.text('Verdadero o falso'), findsOneWidget);
      expect(find.text('Desarrollo'), findsOneWidget);
      expect(find.text('Enunciado'), findsOneWidget);
      expect(find.text('Opción 1'), findsOneWidget);
      expect(find.text('Opción 2'), findsOneWidget);
      expect(find.text('Agregar opción (2 de 6)'), findsOneWidget);

      await tester.tap(find.text('Desarrollo'));
      await tester.pumpAndSettle();
      // El desarrollo no tiene opciones.
      expect(find.text('Opción 1'), findsNothing);
      expect(
        find.text('El estudiante escribirá su respuesta (10 a 1000 '
            'caracteres).'),
        findsOneWidget,
      );
      expect(nota.value.tipo, TipoPregunta.desarrollo);
    });

    testWidgets('agregar y quitar opciones respeta el mínimo', (tester) async {
      final nota = await pumpCard(
        tester,
        const PreguntaReto(
          orden: 1,
          tipo: TipoPregunta.seleccionSimple,
          enunciado: '¿Qué sabes?',
          opciones: ['A', 'B'],
        ),
      );
      // Con 2 opciones no se puede quitar ninguna.
      expect(find.byIcon(Icons.close), findsNothing);
      await tester.tap(find.text('Agregar opción (2 de 6)'));
      await tester.pumpAndSettle();
      expect(nota.value.opciones.length, 3);
      expect(find.byIcon(Icons.close), findsNWidgets(3));
    });

    testWidgets('marcar la correcta con el radio', (tester) async {
      final nota = await pumpCard(
        tester,
        const PreguntaReto(
          orden: 1,
          tipo: TipoPregunta.seleccionSimple,
          enunciado: '¿Qué sabes?',
          opciones: ['A', 'B'],
        ),
      );
      await tester.tap(find.byType(Radio<String>).last);
      await tester.pumpAndSettle();
      expect(nota.value.correcta, 'B');
      expect(find.textContaining('El estudiante no la ve'), findsOneWidget);
    });

    testWidgets('las opciones repetidas se marcan en rojo', (tester) async {
      await pumpCard(
        tester,
        const PreguntaReto(
          orden: 1,
          tipo: TipoPregunta.seleccionSimple,
          enunciado: '¿Qué sabes?',
          opciones: ['A', 'a'],
        ),
      );
      expect(find.text('Repetida'), findsNWidgets(2));
    });
  });

  group('PreguntasSugeridasSheet', () {
    Future<void> pumpSheet(WidgetTester tester,
        {Size size = const Size(768, 900)}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preguntasSugeridasProvider.overrideWith((ref) async => _sugeridas),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: FilledButton(
                    onPressed: () => mostrarPreguntasSugeridas(
                      ctx,
                      areaSlug: 'datos',
                      areaNombre: 'Datos',
                      enunciadosUsados: const {},
                    ),
                    child: const Text('Abrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
    }

    Future<void> _ver(WidgetTester tester, String texto) async {
      final f = find.text(texto);
      if (f.evaluate().isNotEmpty) return;
      await tester.scrollUntilVisible(
        f,
        120,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('muestra el banco, el área primero y busca sin tildes',
        (tester) async {
      await pumpSheet(tester);
      expect(find.text('Preguntas sugeridas'), findsOneWidget);
      // La del área (Datos) aparece.
      await _ver(tester, '¿El Excel usa tablas dinámicas?');
      expect(find.text('¿El Excel usa tablas dinámicas?'), findsOneWidget);
      // Las de otras áreas no se muestran sin "Ver todas".
      expect(find.text('¿Cómo diseñarías una landing page?'), findsNothing);
      // Búsqueda ignorando tildes: "excel" encuentra "El Excel...".
      await tester.enterText(find.byType(TextField), 'excel');
      await tester.pumpAndSettle();
      expect(find.text('¿El Excel usa tablas dinámicas?'), findsOneWidget);
      expect(
          find.text('¿Cuántas horas por día puedes dedicarle?'), findsNothing);
    });

    testWidgets('filtra por tipo', (tester) async {
      await pumpSheet(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Desarrollo'));
      await tester.pumpAndSettle();
      await _ver(tester, 'En pocas palabras, ¿cómo abordarías este reto?');
      expect(
        find.text('En pocas palabras, ¿cómo abordarías este reto?'),
        findsOneWidget,
      );
      expect(find.text('¿El Excel usa tablas dinámicas?'), findsNothing);
    });

    testWidgets('la sugerida ya usada aparece deshabilitada', (tester) async {
      tester.view.physicalSize = const Size(768, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preguntasSugeridasProvider.overrideWith((ref) async => _sugeridas),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: FilledButton(
                    onPressed: () => mostrarPreguntasSugeridas(
                      ctx,
                      areaSlug: 'datos',
                      areaNombre: 'Datos',
                      enunciadosUsados: const {
                        '¿Cuántas horas por día puedes dedicarle?',
                      },
                    ),
                    child: const Text('Abrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      await _ver(tester, 'Ya usada');
      expect(find.text('Ya usada'), findsOneWidget);
    });
  });

  group('Formulario de postulación', () {
    final preguntas = [
      const PreguntaReto(
        orden: 1,
        tipo: TipoPregunta.seleccionSimple,
        enunciado: '¿Qué sabes de Excel?',
        opciones: ['Poco', 'Mucho'],
        correcta: 'Mucho', // NUNCA debe verse.
      ),
      const PreguntaReto(
        orden: 2,
        tipo: TipoPregunta.verdaderoFalso,
        enunciado: '¿El Excel usa tablas dinámicas?',
        correcta: 'Verdadero', // NUNCA debe verse.
      ),
      const PreguntaReto(
        orden: 3,
        tipo: TipoPregunta.desarrollo,
        enunciado: 'Cuéntanos tu idea',
      ),
    ];

    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(768, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: FilledButton(
                  onPressed: () => mostrarFormularioPostulacion(ctx, preguntas),
                  child: const Text('Abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
    }

    testWidgets('dibuja cada tipo y no muestra la correcta', (tester) async {
      await pump(tester);
      expect(find.textContaining('¿Qué sabes de Excel?'), findsOneWidget);
      expect(find.text('Poco'), findsOneWidget);
      expect(find.text('Mucho'), findsOneWidget);
      expect(find.text('Verdadero'), findsOneWidget);
      expect(find.text('Falso'), findsOneWidget);
      expect(find.text('0/1000'), findsOneWidget);
      expect(find.textContaining('orrecta'), findsNothing);
    });

    testWidgets('Enviar solo se activa con las 3 válidas', (tester) async {
      await pump(tester);
      final boton = find.widgetWithText(FilledButton, 'Enviar postulación');
      expect(tester.widget<FilledButton>(boton).onPressed, isNull);

      await tester.tap(find.text('Poco'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verdadero'));
      await tester.pumpAndSettle();
      // Desarrollo vacío: aún deshabilitado.
      expect(tester.widget<FilledButton>(boton).onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'a');
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(boton).onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'Una idea concreta');
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(boton).onPressed, isNotNull);
    });
  });
}
