import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../controllers/perfil_estudiante_controller.dart';
import '../../controllers/providers.dart';

/// Notifica al `redirect` del router cuando cambia la sesión o el perfil.
///
/// `appRouter` se crea UNA sola vez y se actualiza con este listenable; nunca
/// se recrea. Se usa `ping()` en lugar de `notifyListeners()` para no tocar un
/// miembro protegido desde fuera.
class RouterRefresh extends ChangeNotifier {
  void ping() => notifyListeners();
}

final RouterRefresh routerRefresh = RouterRefresh();

/// Datos que el `redirect` del router necesita de forma síncrona.
///
/// Los actualiza [RouterContextSync] (widget raíz). Se cachean aquí porque el
/// `redirect` de go_router es síncrono: no puede `await` el perfil.
class RouterContexto {
  bool haySesion = false;

  /// 'estudiante' | 'empresa' | 'admin' (null si aún no se sabe).
  String? rol;

  /// true mientras no hay datos del perfil (para no redirigir a medias).
  bool perfilCargando = true;

  bool verificado = false;
  bool carnetRegistrado = false;
  bool onboardingCompletado = false;

  void actualizar({
    bool? haySesion,
    String? rol,
    bool limpiarRol = false,
    bool? perfilCargando,
    bool? verificado,
    bool? carnetRegistrado,
    bool? onboardingCompletado,
  }) {
    this.haySesion = haySesion ?? this.haySesion;
    rol = limpiarRol ? null : (rol ?? this.rol);
    this.perfilCargando = perfilCargando ?? this.perfilCargando;
    this.verificado = verificado ?? this.verificado;
    this.carnetRegistrado = carnetRegistrado ?? this.carnetRegistrado;
    this.onboardingCompletado =
        onboardingCompletado ?? this.onboardingCompletado;
  }
}

final routerContexto = RouterContexto();

/// Mantiene [routerContexto] al día y avisa al router.
///
/// Escucha el stream de autenticación y los dos proveedores de perfil. La
/// notificación se hace en un post-frame callback para no avisar durante el
/// build (que terminaría en redirecciones en cascada).
class RouterContextSync extends ConsumerWidget {
  const RouterContextSync({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    // La decisión del router depende SOLO de `studentProfileProvider`: es una
    // consulta simple a `perfiles` (rápida) y trae cédula, verificado y la fecha
    // de onboarding. No se usa `perfilEstudianteProvider` (el RPC
    // `mi_perfil_estudiante`), que es mucho más pesado y, si tarda o falla, no
    // debe dejar al estudiante atrapado en una pantalla que no debe ver.
    final perfilViejo = ref.watch(studentProfileProvider);

    // Sesión: se lee también de forma síncrona para que el `redirect` no se
    // quede atrás justo después del login.
    final haySesion = user != null || haySesionSincrona();

    final viejo = perfilViejo.valueOrNull;
    final rol = viejo?.rol ?? viejo?.tipoCuenta;

    // Si hay sesión (síncrona o por stream) pero el provider del usuario
    // todavía no conoce el usuario, el perfil NO está resuelto: no redirigir.
    // Sin esto, justo después del login el router mandaba al escáner porque
    // `currentUserProvider` aún era null.
    final cargando = (haySesion && user == null) ||
        (perfilViejo.isLoading && viejo == null) ||
        perfilViejo.hasError;

    final onboarding = viejo?.onboardingCompletado ?? false;

    if (haySesion != routerContexto.haySesion ||
        rol != routerContexto.rol ||
        cargando != routerContexto.perfilCargando ||
        (viejo?.isCarnetVerified ?? false) != routerContexto.verificado ||
        (viejo?.cedula != null) != routerContexto.carnetRegistrado ||
        onboarding != routerContexto.onboardingCompletado) {
      routerContexto.actualizar(
        haySesion: haySesion,
        rol: rol,
        limpiarRol: rol == null,
        perfilCargando: cargando,
        verificado: viejo?.isCarnetVerified ?? false,
        carnetRegistrado: viejo?.cedula != null,
        onboardingCompletado: onboarding,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        routerRefresh.ping();
      });
    }

    return child;
  }

}

/// `currentUser` está disponible en cuanto `Supabase.initialize` termina, así
/// que el `redirect` puede saber si hay sesión sin esperar al stream.
bool haySesionSincrona() {
  try {
    return Supabase.instance.client.auth.currentUser != null;
  } catch (_) {
    return false;
  }
}
