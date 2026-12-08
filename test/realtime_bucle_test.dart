import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unimet_app/core/realtime/realtime_sync.dart';

/// Regresión: un canal que error NO debe reentrar en su propio reintento.
///
/// Antes, `_alCambiarEstado` → `_activarSondeo` → `_reintentarCanales` →
/// `_abrirCanales` volvía a suscribir canales desde el callback de error y el
/// isolate de UI hacía Stack Overflow ("la app no responde").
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

  testWidgets('Los canales de Realtime no crecen sin tope cuando fallan',
      (tester) async {
    final c = RealtimeController(_RefFalso());
    c.sincronizar('u1');

    // 10 s: en test no hay WebSocket, así que los canales fallan.
    await tester.pump(const Duration(seconds: 10));

    final canales = Supabase.instance.client.getChannels().length;
    // ignore: avoid_print
    print('canales activos tras 10 s = $canales');

    // Sin tope, este número se dispara (el test anterior hacía Stack Overflow).
    expect(canales, lessThan(20),
        reason: 'Los canales deben tener un tope de reintentos.');
    c.detener();
    // El propio Supabase deja un timer de "desconexión pendiente": hay que
    // dejar que corra para que el test no termine con timers vivos.
    await tester.pump(const Duration(seconds: 60));
  });
}

class _RefFalso implements Ref<Object?> {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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
