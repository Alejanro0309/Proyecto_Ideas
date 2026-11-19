import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unimet_app/core/theme/breakpoints.dart';
import 'package:unimet_app/views/auth/login_screen.dart';
import 'package:unimet_app/views/screens/landing_screen.dart';

class _MemoriaLocalStorage implements LocalStorage {
  final Map<String, String> _datos = {};

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> accessToken() async => _datos['access_token'];

  @override
  Future<bool> hasAccessToken() =>
      Future.value(_datos.containsKey('access_token'));

  @override
  Future<void> persistSession(String session) async {
    _datos['access_token'] = session;
  }

  @override
  Future<void> removePersistedSession() async => _datos.clear();

  @override
  Future<String?> currentSession() async => _datos['access_token'];
}

const _tamanos = [
  Size(320, 568),
  Size(360, 640),
  Size(390, 844),
  Size(412, 915),
  Size(768, 1024),
  Size(844, 390),
  Size(1280, 800),
];

/// Tamaño de letra del sistema: 100 %, 130 % y 200 %.
const _escaladores = [1.0, 1.3, 2.0];

/// Ancho pintado de un texto de la pantalla.
double _anchoDe(WidgetTester tester, String texto) {
  final ro = tester.renderObject<RenderParagraph>(find.text(texto));
  return ro.size.width;
}

/// Ancho que el texto ocuparia sin restricciones: si el pintado es menor, se
/// esta recortando con puntos suspensivos.
double _anchoIntrinsecoDe(WidgetTester tester, String texto) {
  final ro = tester.renderObject<RenderParagraph>(find.text(texto));
  final span = ro.text as TextSpan;
  final tp = TextPainter(
    text: TextSpan(text: span.text, style: span.style),
    textDirection: TextDirection.ltr,
    textScaler: ro.textScaler,
  )..layout();
  return tp.width;
}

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

  for (final size in _tamanos) {
    for (final escala in _escaladores) {
      final etiqueta =
          '${size.width.toInt()}x${size.height.toInt()} @${(escala * 100).round()}%';

      testWidgets('La landing no se desborda en $etiqueta', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = escala;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: LandingScreen())),
        );
        await tester.pumpAndSettle(const Duration(seconds: 2));

        expect(tester.takeException(), isNull);
        expect(find.text('Ingresar'), findsWidgets);
      });

      testWidgets('El login no se desborda en $etiqueta', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = escala;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: LoginScreen())),
        );
        await tester.pumpAndSettle(const Duration(seconds: 2));

        expect(tester.takeException(), isNull);
        expect(find.text('Ingresar'), findsWidgets);
        // "Volver al inicio" no debe ir cortado en el telefono con el texto al
        // 100 %: antes el logo le robaba la mitad de la fila y quedaba en
        // "Volver al i…". Con la letra al 130 %/200 % en un telefono estrecho
        // recortar es lo correcto (antes desbordaba).
        if (escala == 1.0 &&
            Breakpoints.deAncho(size.width) == TipoPantalla.compacto) {
          expect(
              _anchoDe(tester, 'Volver al inicio'),
              greaterThanOrEqualTo(
                  _anchoIntrinsecoDe(tester, 'Volver al inicio') - 1));
        }
      });
    }
  }

  testWidgets('El login en modo registro no se desborda en 320x568 @200%',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: LoginScreen(registerInicial: true)),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(tester.takeException(), isNull);
    expect(find.text('Crear cuenta'), findsWidgets);
  });
}
