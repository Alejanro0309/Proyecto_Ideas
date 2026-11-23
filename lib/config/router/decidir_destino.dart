import 'pruebas_config.dart';
import 'rutas.dart';

/// Decisión del router sobre a dónde va un estudiante. Función PURA (sin
/// llamadas asíncronas ni estado global) para poder probarla.
///
/// ─────────────────────────────────────────────────────────────────────
/// TABLA DE DECISIÓN (orden de prioridad)
/// ─────────────────────────────────────────────────────────────────────
/// 0. Ruta pública (/landing, /login, /register, /cv/:token,
///    /verificar/:codigo)                              → no redirigir
/// 1. Sin sesión y ruta no pública                       → /login
/// 2. Rol empresa o admin:
///      · está en una ruta de estudiante o de escáner/onboarding
///        → /empresa  (empresa)  o  /revisiones (admin)
///      · otherwise                                      → no redirigir
/// 3. Estudiante y el perfil está cargando                → no redirigir
///      (nunca redirigir con datos a medias: eso causa bucles)
/// 4. Estudiante SIN carnet (no verificado y sin cédula):
///      · ya está en el escáner o en /scan-result        → no redirigir
///      · está en /completar-perfil                       → /scanner
///      · cualquier otra ruta de la app                   → /scanner
/// 5. Estudiante con carnet (o verificado) pero onboarding
///    incompleto:
///      · está en /completar-perfil                       → no redirigir
///      · está en el escáner o /scan-result               → /completar-perfil
///      · cualquier otra ruta de la app                   → /completar-perfil
/// 6. Estudiante completo:
///      · está en /completar-perfil, escáner o /scan-result → /panel
///      · otherwise                                      → no redirigir
/// ─────────────────────────────────────────────────────────────────────
///
/// Nota: "carnet" se considera registrado si `carnetRegistrado` (la cédula) o
/// `verificado` son true. El escáner solo se pide cuando faltan las dos.
String? decidirDestino({
  required String ubicacion,
  required bool haySesion,
  required String? rol,
  required bool perfilCargando,
  required bool verificado,
  required bool carnetRegistrado,
  required bool onboardingCompletado,
}) {
  // 0. Rutas públicas: sin sesión y sin barra.
  if (_esRutaPublica(ubicacion)) return null;

  // 1. Sin sesión: las pantallas de estudiante, el escáner y el onboarding
  //    piden pasar por login. Las de empresa se dejan como estaban (su shell
  //    ya gestiona su propio estado).
  if (!haySesion) {
    if (_esRutaDeEstudiante(ubicacion) ||
        ubicacion == AppRoutes.completarPerfil ||
        _esRutaDeEscaneo(ubicacion)) {
      return AppRoutes.login;
    }
    return null;
  }

  // 2. Empresa y admin no pasan por escáner ni onboarding.
  if (rol == 'empresa' || rol == 'admin') {
    final destino = rol == 'empresa' ? AppRoutes.empresa : AppRoutes.revisiones;
    if (_esRutaDeEstudiante(ubicacion) ||
        _esRutaDeEscaneo(ubicacion) ||
        ubicacion == AppRoutes.completarPerfil) {
      return destino;
    }
    return null;
  }

  // 3. Perfil cargando: no redirigir (evita bucles).
  if (perfilCargando) return null;

  final tieneCarnet = carnetRegistrado || verificado;

  // 4. Sin carnet → escáner.
  if (!tieneCarnet) {
    if (_esRutaDeEscaneo(ubicacion)) return null;
    return AppRoutes.scanner;
  }

  // 5. Con carnet pero sin onboarding → "Completa tu perfil".
  if (!onboardingCompletado) {
    if (ubicacion == AppRoutes.completarPerfil) return null;
    return AppRoutes.completarPerfil;
  }

  // 6. Completo: si está en una pantalla previa, al panel.
  if (ubicacion == AppRoutes.completarPerfil || _esRutaDeEscaneo(ubicacion)) {
    return AppRoutes.panel;
  }
  return null;
}

/// Rutas que se pueden abrir sin sesión.
bool _esRutaPublica(String u) {
  // La página de pruebas solo existe con --dart-define=PRUEBAS=true.
  if (kPruebas && u == '/prueba-contrasena') return true;
  if (u == AppRoutes.splash ||
      u == AppRoutes.landing ||
      u == AppRoutes.onboarding ||
      u == AppRoutes.login ||
      u == AppRoutes.register) {
    return true;
  }
  // /cv/:token y /verificar/:codigo (con o sin parámetro).
  return u.startsWith('${AppRoutes.cvPublico}/') ||
      u.startsWith('${AppRoutes.verificarLogro}/') ||
      u == AppRoutes.cvPublico ||
      u == AppRoutes.verificarLogro;
}

/// Rutas del escáner de carnet (permitidas solo mientras falte el carnet).
bool _esRutaDeEscaneo(String u) =>
    u == AppRoutes.scanner || u == AppRoutes.scanResult;

/// Rutas que un estudiante no puede abrir mientras falte el carnet o el
/// onboarding (también las intentan abrir las empresas).
bool _esRutaDeEstudiante(String u) =>
    u == AppRoutes.panel ||
    u == AppRoutes.retos ||
    u.startsWith('${AppRoutes.retos}/') ||
    u == AppRoutes.curriculum ||
    u == AppRoutes.notificaciones ||
    u == AppRoutes.escanearQr ||
    u == AppRoutes.profile ||
    u == AppRoutes.home;
