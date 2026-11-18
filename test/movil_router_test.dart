import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unimet_app/config/router/app_router.dart';
import 'package:unimet_app/core/theme/app_theme.dart';

import 'helpers/router_test_helper.dart';

class _MemoriaLocalStorage implements LocalStorage {
  final Map<String, String> _datos = {};

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> accessToken() async => _datos['access_token'];

  @override
  Future<bool> hasAccessToken() => Future.value(_datos.containsKey('access_token'));

  @override
  Future<void> persistSession(String session) async {}

  @override
  Future<void> removePersistedSession() async => _datos.clear();

  @override
  Future<String?> currentSession() async => _datos['access_token'];
}

/// Navega la app real (router + tema) en un tamaño y comprueba que no haya
/// desbordes. No juzga contenidos: solo que todo quepa y sea alcanzable.
Future<void> _probarRutas(
  WidgetTester tester, {
  required Size tamano,
  required List<String> rutas,
  required void Function() contexto,
}) async {
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        theme: buildRumboTheme(),
        routerConfig: appRouter,
      ),
    ),
  );
  await tester.pumpAndSettle(const Duration(seconds: 2));

  for (final ruta in rutas) {
    contexto();
    appRouter.go(ruta);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    final ex = tester.takeException();
    if (ex != null) {
      // ignore: avoid_print
      debugDumpRenderTree();
      // ignore: avoid_print
      print('DESBRORDE $tamano $ruta -> $ex');
    }
    expect(ex, isNull, reason: 'Desborde en $ruta a ${tamano.width} px');
  }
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

  const estudiante = [
    '/panel',
    '/retos',
    '/curriculum',
    '/profile',
    '/escanear-qr',
    '/cv/XYZ',
    '/verificar/RB-0000',
  ];

  const empresa = [
    '/empresa/panel',
    '/empresa/retos',
    '/empresa/retos/nuevo',
    '/empresa/perfil',
  ];

  for (final tamano in const [Size(360, 640), Size(1280, 800)]) {
    final etiqueta = '${tamano.width.toInt()}x${tamano.height.toInt()}';

    testWidgets('Estudiante sin desbordes en $etiqueta', (tester) async {
      await _probarRutas(
        tester,
        tamano: tamano,
        rutas: estudiante,
        contexto: simularEstudianteCompleto,
      );
    });

    testWidgets('Empresa sin desbordes en $etiqueta', (tester) async {
      await _probarRutas(
        tester,
        tamano: tamano,
        rutas: empresa,
        contexto: simularEmpresaConSesion,
      );
    });
  }
}
