/// Nombres de rutas para navegación type-safe.
///
/// Están en un archivo aparte (sin go_router) para que la función de decisión
/// (`decidir_destino.dart`) y las pruebas unitarias puedan usarlas sin arrastrar
/// el router.
abstract class AppRoutes {
  // Rutas existentes (no se cambian)
  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String register = '/register';
  static const String home = '/home';
  static const String scanner = '/scanner';
  static const String scanResult = '/scan-result';
  static const String profile = '/profile';

  // Pantallas del rediseño RUMBO
  static const String landing = '/landing';
  static const String panel = '/panel';
  static const String retos = '/retos';
  static const String curriculum = '/curriculum';
  static const String revisiones = '/revisiones';

  /// Todas las notificaciones del estudiante.
  static const String notificaciones = '/notificaciones';

  // "Completa tu perfil": después del carnet y antes del panel.
  static const String completarPerfil = '/completar-perfil';

  // Pantallas de empresa
  static const String empresa = '/empresa';
  static const String empresaRetos = '/empresa/retos';
  static const String empresaRetoNuevo = '/empresa/retos/nuevo';
  static const String empresaEscanear = '/empresa/escanear';
  static const String empresaPerfil = '/empresa/perfil';

  // Rutas PÚBLICAS (sin sesión y sin barra de navegación)
  static const String cvPublico = '/cv';
  static const String verificarLogro = '/verificar';

  // Escáner de QR del currículum (estudiante)
  static const String escanearQr = '/escanear';
}
