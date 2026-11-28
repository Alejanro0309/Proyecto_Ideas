import 'package:unimet_app/config/router/router_contexto.dart';

/// Simula un estudiante con sesión, carnet y onboarding completos.
///
/// Los tests que navegan con el router real (`appRouter.go(...)`) necesitan que
/// el contexto del router sepa que hay una sesión; si no, el `redirect` manda a
/// `/login`. En la app real lo hace `RouterContextSync` (widget raíz).
void simularEstudianteCompleto() {
  routerContexto.actualizar(
    haySesion: true,
    rol: 'estudiante',
    perfilCargando: false,
    verificado: true,
    carnetRegistrado: true,
    onboardingCompletado: true,
  );
}

/// Simula una cuenta de empresa con sesión.
void simularEmpresaConSesion() {
  routerContexto.actualizar(
    haySesion: true,
    rol: 'empresa',
    perfilCargando: false,
  );
}

/// Deja el contexto del router en su estado inicial (sin sesión).
void limpiarContextoRouter() {
  routerContexto.actualizar(
    haySesion: false,
    limpiarRol: true,
    perfilCargando: true,
    verificado: false,
    carnetRegistrado: false,
    onboardingCompletado: false,
  );
}
