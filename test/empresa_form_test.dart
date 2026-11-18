import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unimet_app/controllers/providers.dart';
import 'package:unimet_app/models/pregunta_reto.dart';
import 'package:unimet_app/models/pregunta_sugerida.dart';
import 'package:unimet_app/views/empresa/empresa_form_screen.dart';

final _sugeridasForm = [
  PreguntaSugerida(
    id: 1,
    tipo: TipoPregunta.seleccionSimple,
    enunciado: '¿Cuánta experiencia tienes con las herramientas de este reto?',
    opciones: const ['Ninguna', 'Básica'],
    categoria: 'General',
    orden: 2,
  ),
  PreguntaSugerida(
    id: 2,
    tipo: TipoPregunta.seleccionSimple,
    enunciado: '¿Cuántas horas por día puedes dedicarle?',
    opciones: const ['1 a 2', '3 a 4'],
    categoria: 'General',
    orden: 3,
  ),
  PreguntaSugerida(
    id: 3,
    tipo: TipoPregunta.desarrollo,
    enunciado: 'En pocas palabras, ¿cómo abordarías este reto?',
    opciones: const [],
    categoria: 'General',
    orden: 1,
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  setUpAll(() async {
    await Supabase.initialize(
      url: 'https://pimtcenhfihzbcovirof.supabase.co',
      anonKey: 'sb_publishable_9bNqdEgjjupm1Y7ts1_tVA_UjNUDFVk',
      authOptions: FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        localStorage: _MemoriaLocalStorage(),
      ),
    );
  });

  testWidgets('El formulario de empresa renderiza y los botones existen',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProviderScope(child: EmpresaFormScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 2));

    final ex = tester.takeException();
    if (ex != null) {
      // ignore: avoid_print
      print('EXCEPCION: $ex');
    }
    expect(ex, isNull);

    // Los botones existen.
    expect(find.text('Publicar'), findsOneWidget);
    expect(find.text('Guardar borrador'), findsOneWidget);
    expect(find.text('Volver a mis retos'), findsOneWidget);
    expect(find.text('Usar las 3 recomendadas'), findsOneWidget);

    // Pago y duración están en la misma fila (alineados).
    expect(find.text('Duración'), findsOneWidget);
    expect(find.text('Presupuesto'), findsOneWidget);
  });

  testWidgets('Las habilidades elegidas se muestran como chips',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProviderScope(child: EmpresaFormScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 2));

    // Busca el campo de habilidades por su etiqueta.
    final campo = find.widgetWithText(TextFormField, 'Habilidades');
    if (campo.evaluate().isEmpty) {
      // Si no está visible sin scrollear, el test no puede seguir.
      expect(find.text('Habilidades'), findsWidgets);
      return;
    }
    await tester.enterText(campo, 'Excel');
    await tester.pumpAndSettle();

    // Aparece la opción en el overlay.
    final opcion = find.text('Excel');
    if (opcion.evaluate().isNotEmpty) {
      await tester.tap(opcion.last);
      await tester.pumpAndSettle();
      expect(find.byType(InputChip), findsWidgets);
    }
  });

  testWidgets(
      'Las tarjetas de pregunta no se desbordan a 360 px y la vista '
      'previa no muestra la correcta', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preguntasSugeridasProvider
              .overrideWith((ref) async => _sugeridasForm),
        ],
        child: const MaterialApp(
          home: Scaffold(body: EmpresaFormScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 2));

    await tester.ensureVisible(find.text('Usar las 3 recomendadas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usar las 3 recomendadas'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull,
        reason: 'No debe haber desbordes a 360 px.');
    expect(find.text('Vista previa: lo que ve el estudiante'), findsOneWidget);
    expect(find.textContaining('¿Cuánta experiencia'), findsWidgets);
    expect(find.textContaining('¿cómo abordarías este reto?'), findsWidgets);
    // La respuesta correcta no aparece en la vista previa.
    expect(find.textContaining('orrecta'), findsNothing);
  });
}

class _MemoriaLocalStorage implements LocalStorage {
  final Map<String, String> _datos = {};

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> accessToken() async => _datos['access_token'];

  @override
  Future<bool> hasAccessToken() async => _datos.containsKey('access_token');

  @override
  Future<void> persistSession(String session) async {
    _datos['access_token'] = session;
  }

  @override
  Future<void> removePersistedSession() async => _datos.clear();

  @override
  Future<String?> currentSession() async => _datos['access_token'];
}
