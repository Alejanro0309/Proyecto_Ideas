import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../views/carnet_scan_screen.dart';
import '../../views/curriculum/curriculum_screen.dart';
import '../../views/cv/cv_publico_screen.dart';
import '../../views/escanear_qr_screen.dart';
import '../../views/cv/verificar_logro_screen.dart';
import '../../views/screens/landing_screen.dart';
import '../../views/empresa/empresa_detalle_screen.dart';
import '../../views/empresa/empresa_form_screen.dart';
import '../../views/empresa/empresa_shell_screen.dart';
import '../../views/empresa/empresa_perfil_screen.dart';
import '../../views/empresa/empresa_retos_screen.dart';
import '../../views/retos/explorar_retos_screen.dart';
import '../../views/retos/widgets/reto_detalle_screen.dart';
import '../../views/retos/widgets/retos_layout.dart';
import '../../views/retos/widgets/revisiones_screen.dart';
import '../../views/auth/login_screen.dart';
import '../../views/screens/home/home_screen.dart';
import '../../views/screens/profile/profile_screen.dart';
import '../../views/screens/scanner/scan_result_screen.dart';
import '../../views/perfil/completar_perfil_screen.dart';
import '../../views/student/notificaciones_screen.dart';
import '../../views/student/student_shell_screen.dart';

/// Nombres de rutas para navegación type-safe.
///
/// Viven en `rutas.dart` (sin go_router) para que `decidir_destino.dart` y las
/// pruebas puedan usarlas sin arrastrar el router. Aquí se reexportan para no
/// cambiar los imports existentes.
export 'rutas.dart' show AppRoutes;
import 'decidir_destino.dart';
import 'pruebas_config.dart';
import 'rutas.dart';
import 'router_contexto.dart';
import '../../core/perf/perf_log.dart';
import '../../views/screens/pruebas/prueba_contrasena_screen.dart';

/// Configuración de GoRouter.
final GoRouter appRouter = GoRouter(
  initialLocation: AppRoutes.landing,
  debugLogDiagnostics: false,
  // El router se crea UNA sola vez; este listenable lo vuelve a evaluar el
  // `redirect` cuando cambian la sesión o el perfil.
  refreshListenable: routerRefresh,
  redirect: (context, state) {
    final ubicacion = state.uri.toString();
    PerfLog.tick('redirect');
    final destino = decidirDestino(
      ubicacion: ubicacion,
      haySesion: routerContexto.haySesion || haySesionSincrona(),
      rol: routerContexto.rol,
      perfilCargando: routerContexto.perfilCargando,
      verificado: routerContexto.verificado,
      carnetRegistrado: routerContexto.carnetRegistrado,
      onboardingCompletado: routerContexto.onboardingCompletado,
    );
    PerfLog.note('redirect $ubicacion -> ${destino ?? '(null)'}');
    return destino;
  },
  routes: [
    // La landing es la página inicial de la app (antes era el splash).
    GoRoute(
      path: AppRoutes.landing,
      builder: (context, state) => const LandingScreen(),
    ),
    // Alias de compatibilidad: el código de error y otros flujos usan
    // la ruta '/onboarding' aunque la pantalla real es la landing.
    GoRoute(
      path: AppRoutes.onboarding,
      builder: (context, state) => const LandingScreen(),
    ),
    GoRoute(
      path: AppRoutes.login,
      builder: (context, state) => const LoginScreen(),
    ),
    // Registro: mismo archivo que el login, en modo "Crear cuenta".
    GoRoute(
      path: AppRoutes.register,
      builder: (context, state) => const LoginScreen(registerInicial: true),
    ),
    GoRoute(
      path: AppRoutes.home,
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: AppRoutes.panel,
      builder: (context, state) => const StudentShellScreen(),
    ),
    GoRoute(
      path: AppRoutes.retos,
      builder: (context, state) =>
          const RetosLayout(child: ExplorarRetosScreen()),
    ),
    GoRoute(
      path: AppRoutes.curriculum,
      builder: (context, state) => const RetosLayout(child: CurriculumScreen()),
    ),
    // Detalle de reto: /retos/:id, dentro del layout con navegación.
    GoRoute(
      path: '${AppRoutes.retos}/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        return RetosLayout(child: RetoDetalleScreen(id: id));
      },
    ),
    // Revisiones: solo empresa/admin.
    GoRoute(
      path: AppRoutes.revisiones,
      builder: (context, state) => const RevisionesScreen(),
    ),
    // Todas las notificaciones del estudiante, con la barra de navegación.
    GoRoute(
      path: AppRoutes.notificaciones,
      builder: (context, state) =>
          const RetosLayout(child: NotificacionesScreen(), currentIndex: 0),
    ),
    // Pantallas de empresa: todas dentro del shell con la barra de navegación.
    GoRoute(
      path: AppRoutes.empresa,
      builder: (context, state) => const EmpresaShellScreen(),
      routes: [
        GoRoute(
          path: 'retos',
          builder: (context, state) => const EmpresaShellScreen(),
          routes: [
            GoRoute(
              path: 'nuevo',
              // Hija del shell: recibe su Scaffold y su barra.
              builder: (context, state) => const EmpresaShellScreen(
                inicio: PantallaInicial.formReto,
              ),
            ),
            GoRoute(
              path: ':id',
              builder: (context, state) => EmpresaShellScreen(
                inicio: PantallaInicial.detalleReto,
                retoId: state.pathParameters['id'] ?? '',
                pestanaInicial: int.tryParse(
                      state.uri.queryParameters['pestana'] ?? '0',
                    ) ??
                    0,
              ),
            ),
            GoRoute(
              path: ':id/editar',
              builder: (context, state) => EmpresaShellScreen(
                inicio: PantallaInicial.formReto,
                retoId: state.pathParameters['id'],
              ),
            ),
          ],
        ),
        GoRoute(
          path: 'escanear',
          builder: (context, state) => const EmpresaShellScreen(),
        ),
        GoRoute(
          path: 'perfil',
          builder: (context, state) => const EmpresaShellScreen(),
        ),
      ],
    ),
    GoRoute(
      path: AppRoutes.escanearQr,
      builder: (context, state) =>
          const RetosLayout(child: EscanearQrScreen()),
    ),
    GoRoute(
      path: AppRoutes.scanner,
      builder: (context, state) => const CarnetScanScreen(),
    ),
    GoRoute(
      path: AppRoutes.scanResult,
      builder: (context, state) {
        final scannedData = state.extra;
        return ScanResultScreen(scannedData: scannedData);
      },
    ),
    // "Completa tu perfil": tras el carnet y antes del panel. Fuera de los
    // layouts con barra (el estudiante aún no está dentro de la app).
    GoRoute(
      path: AppRoutes.completarPerfil,
      builder: (context, state) => const CompletarPerfilScreen(),
    ),
    GoRoute(
      path: AppRoutes.profile,
      builder: (context, state) => const RetosLayout(child: ProfileScreen()),
    ),
    // ── PÚBLICAS: fuera de los layouts con barra de navegación ──────
    // Se abren sin sesión (quien escanea el QR con la cámara del teléfono).
    // Refrescar (F5) en /#/cv/<token> funciona porque la ruta es estática.
    GoRoute(
      path: '${AppRoutes.cvPublico}/:token',
      builder: (context, state) => CvPublicoScreen(
        token: state.pathParameters['token'] ?? '',
      ),
    ),
    GoRoute(
      path: '${AppRoutes.verificarLogro}/:codigo',
      builder: (context, state) => VerificarLogroScreen(
        codigo: state.pathParameters['codigo'] ?? '',
      ),
    ),
    // Ruta de PRUEBAS: solo se registra con --dart-define=PRUEBAS=true.
    if (kPruebas)
      GoRoute(
        path: '/prueba-contrasena',
        builder: (context, state) => const PruebaContrasenaScreen(),
      ),
  ],
);
