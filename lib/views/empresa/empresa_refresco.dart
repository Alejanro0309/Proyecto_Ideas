import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../controllers/empresa_retos_controller.dart';
import '../../controllers/reto_gestion_controller.dart';

/// Recarga en silencio TODO lo de la empresa.
///
/// - La lista de "Mis retos" y los contadores del Panel.
/// - El punto naranja de la barra (derivado del mismo controller).
/// - El detalle del reto que esté abierto, si se pasa [retoId].
///
/// Es "silenciosa": no muestra esqueleto ni spinner, no pierde el scroll ni el
/// filtro, y **nunca dispara otra recarga** (solo lee y reescribe estado).
///
/// Regla de oro: llamarla DESPUÉS de que el servidor confirme y ANTES de
/// navegar de vuelta. Así lo que creó/editó/cerró/eliminó aparece al instante,
/// sin refrescar la página a mano.
Future<void> refrescarDatosEmpresa(WidgetRef ref, {String? retoId}) async {
  try {
    // Lista + contadores (y por tanto la barra y el Panel).
    await ref
        .read(empresaRetosControllerProvider.notifier)
        .cargar(silenciosa: true);

    // Detalle abierto: solo si se sabe cuál es.
    final id = retoId;
    if (id != null && id.isNotEmpty) {
      await ref
          .read(retoGestionControllerProvider(id).notifier)
          .cargar(silenciosa: true);
    }
  } catch (_) {
    // Un fallo de red no debe romper la navegación ni borrar lo que ya había:
    // la pantalla sigue mostrando sus datos.
  }
}
