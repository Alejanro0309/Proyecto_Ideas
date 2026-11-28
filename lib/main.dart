import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_theme.dart' as rumbo;
import 'config/router/app_router.dart';
import 'config/router/router_contexto.dart';
import 'config/app_constants.dart';
import 'controllers/auth_session_sync.dart';
import 'core/build_info.dart';
import 'controllers/reto_logos_controller.dart';
import 'views/widgets/realtime_snackbars.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Sello de compilación: una sola línea en la consola al arrancar. No se
  // muestra en la interfaz; sirve para saber qué versión corre cada sitio.
  debugPrint(buildIdTexto);

  // Inicializar los nombres de fecha en español ("20 oct", "dic", etc.).
  // Sin esto, DateFormat('d MMM', 'es') lanza LocaleDataException en cada
  // tarjeta de reto (pedido en explorar_retos_fullstack.md, sección 4).
  try {
    await initializeDateFormatting('es', null);
  } catch (e) {
    debugPrint('No se pudieron cargar los datos de fecha en español: $e');
  }

  // Personalizar el widget de error para que en producción (Netlify)
  // nunca se muestre la "pantalla gris" vacía, sino el motivo del fallo.
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      color: Colors.white,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: Color(0xFFD32F2F), size: 54),
                const SizedBox(height: 16),
                const Text(
                  'Error al cargar la pantalla',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF003A70),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  details.exceptionAsString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.black87, fontSize: 13),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () {
                    // Intento de volver al inicio
                    appRouter.go(AppRoutes.onboarding);
                  },
                  child: const Text('Volver al inicio'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  };

  // 1. Cargar variables de entorno sin que bloquee si falla (en Netlify no suele haber .env)
  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    debugPrint('Nota: .env no cargado ($e). Usando valores configurados.');
  }

  // 2. Inicializar Supabase de forma protegida
  try {
    final supabaseUrl = dotenv.env['SUPABASE_URL'] ??
        'https://pimtcenhfihzbcovirof.supabase.co';
    final supabaseAnonKey = dotenv.env['SUPABASE_ANON_KEY'] ??
        'sb_publishable_9bNqdEgjjupm1Y7ts1_tVA_UjNUDFVk';

    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseAnonKey,
    );
    debugPrint('Supabase inicializado correctamente.');
  } catch (e) {
    debugPrint('Error inicializando Supabase: $e');
  }

  // 3. Ejecutar la app
  runApp(const ProviderScope(child: UnimetApp()));
}

class UnimetApp extends ConsumerStatefulWidget {
  const UnimetApp({super.key});

  @override
  ConsumerState<UnimetApp> createState() => _UnimetAppState();
}

class _UnimetAppState extends ConsumerState<UnimetApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Al volver a la pestaña o a la app, revalida los logos en segundo plano
    // (se sigue mostrando lo que ya había hasta que llega lo nuevo).
    if (state == AppLifecycleState.resumed) {
      ref.read(retoLogosProvider.notifier).revalidar();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Limpia los datos del usuario anterior al cambiar de cuenta y mantiene al
    // día el contexto que usa el `redirect` del router.
    return RouterContextSync(
      child: AuthSessionSync(
        child: MaterialApp.router(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: rumbo.buildRumboTheme(),
        darkTheme: rumbo.buildRumboTheme(),
        themeMode:
            ThemeMode.light, // Modo claro por defecto para consistencia visual
        // Localizaciones en español: sin esto, `showDatePicker(locale: 'es')`
        // lanza "No MaterialLocalizations found" y rompe la pantalla en web.
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [
          Locale('es'),
          Locale('en'),
        ],
        locale: const Locale('es'),
        routerConfig: appRouter,
        // Avisos de Realtime (SnackBar con acción "Ver") en toda la app.
          builder: (context, child) =>
              RealtimeSnackbars(child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
  }
}
