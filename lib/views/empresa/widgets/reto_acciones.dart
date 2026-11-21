import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../controllers/empresa_retos_controller.dart';
import '../../../controllers/reto_gestion_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/reto_empresa.dart';
import '../../widgets/app_snack.dart';

/// UN solo código para las acciones del reto.
///
/// Tanto el menú de 3 puntos de "Mis retos" como el encabezado del detalle
/// llaman a estas funciones: así el diálogo, el estado de carga, el mensaje y
/// el refresco son exactamente los mismos desde todos los botones.

/// Estilo del menú de 3 puntos: fondo BLANCO, borde fino, sombra suave y texto
/// azul marino. (Antes heredaba el tono durazno del `ColorScheme.fromSeed`.)
///
/// `showMenu` no acepta `MenuStyle` (solo `PopupMenuButton`), así que el estilo
/// se reparte en sus parámetros.
class EstiloMenuReto {
  const EstiloMenuReto();

  Color? get color => AppColors.white;
  Color? get shadowColor => const Color(0x330D1B2A);
  Color? get surfaceTintColor => Colors.transparent;
  double? get elevation => 6;
  EdgeInsetsGeometry? get menuPadding =>
      const EdgeInsets.symmetric(vertical: 8);
  ShapeBorder get shape => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.line),
      );
}

/// Texto azul marino para las acciones normales del menú.
TextStyle textoMenuReto() => const TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: AppColors.navy900,
    );

/// Texto ROJO para "Eliminar" (siempre disponible).
TextStyle textoMenuEliminar() => const TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: AppColors.error,
    );

/// Mensaje de error de eliminar según el código del servidor.
String mensajeErrorEliminar(String? codigo) => switch (codigo) {
      ResultadoAccionReto.codigoActividad =>
        'Este reto ya tiene un estudiante seleccionado y no se puede eliminar.',
      ResultadoAccionReto.codigoSinPermiso =>
        'No tienes permiso para eliminar este reto.',
      ResultadoAccionReto.codigoNoEncontrado => 'Este reto ya no existe.',
      _ => 'No pudimos eliminar el reto. Intenta de nuevo.',
    };

/// Mensaje de error de cerrar según el código del servidor.
String mensajeErrorCerrar(String? codigo) => switch (codigo) {
      ResultadoAccionReto.codigoSinPermiso =>
        'No tienes permiso para cerrar este reto.',
      ResultadoAccionReto.codigoNoEncontrado => 'Este reto ya no existe.',
      _ => 'No pudimos cerrar el reto. Intenta de nuevo.',
    };

/// Cierra un reto. Lo usan el menú de 3 puntos y el botón del detalle.
Future<void> cerrarRetoAccion(
  BuildContext context,
  WidgetRef ref,
  String retoId,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('¿Cerrar este reto?'),
      content: const Text(
        'Dejará de recibir postulaciones. Los estudiantes que ya trabajan en '
        'él podrán terminar.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(d, true),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;

  final resultado =
      await ref.read(empresaRetosControllerProvider.notifier).cerrar(retoId);
  if (!context.mounted) return;

  if (resultado.exito) {
    // El detalle debe pasar a "Cerrado" y ocultar su botón.
    ref.invalidate(retoGestionControllerProvider(retoId));
    AppSnack.exito(context, 'Reto cerrado');
    return;
  }
  if (resultado.codigo == ResultadoAccionReto.codigoEstadoInvalido) {
    AppSnack.error(context, 'Este reto ya estaba cerrado.');
    return;
  }
  AppSnack.error(context, mensajeErrorCerrar(resultado.codigo));
}

/// Elimina un reto. Devuelve true si se borró.
///
/// [postulacionesSinAceptar] y [puedeEliminarLocal] son el respaldo cuando la
/// rpc de estado falla (por ejemplo antes de aplicar el SQL): el servidor
/// siempre tiene la última palabra al confirmar.
Future<bool> eliminarRetoAccion(
  BuildContext context,
  WidgetRef ref,
  String retoId, {
  int postulacionesSinAceptar = 0,
  bool? puedeEliminarLocal,
}) async {
  final controller = ref.read(empresaRetosControllerProvider.notifier);

  EstadoEdicionReto? estado;
  try {
    estado = await controller.estadoEdicion(retoId);
  } catch (e, st) {
    // Sin estado no se pueden ofrecer los bloqueos: se avisa y se deja que el
    // servidor decida al confirmar.
    debugPrint('[reto-acciones] estado_edicion_reto FALLÓ: $e\n$st');
  }
  if (!context.mounted) return false;

  final puedeEliminar = estado?.puedeEliminar ?? (puedeEliminarLocal ?? true);
  final postulaciones = estado?.postulacionesTotal ?? postulacionesSinAceptar;

  if (!puedeEliminar) {
    final cerrar = await _dialogoNoEliminable(context, estado);
    if (cerrar == true && context.mounted) {
      await cerrarRetoAccion(context, ref, retoId);
    }
    return false;
  }

  final ok = await _dialogoConfirmarEliminar(context, postulaciones);
  if (ok != true || !context.mounted) return false;

  // Estado de carga mientras el servidor borra.
  final contextoDeCarga = _mostrarCarga(context);
  final resultado = await controller.eliminar(retoId);
  if (contextoDeCarga.mounted) {
    Navigator.of(contextoDeCarga).pop();
  }
  if (!context.mounted) return false;

  if (resultado.exito) {
    AppSnack.exito(context, 'Reto eliminado');
    return true;
  }
  AppSnack.error(context, mensajeErrorEliminar(resultado.codigo));
  return false;
}

Future<bool?> _dialogoNoEliminable(
  BuildContext context,
  EstadoEdicionReto? estado,
) {
  return showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      icon: const Icon(
        Icons.error_outline,
        color: AppColors.error,
        size: 32,
      ),
      title: const Text('No puedes eliminar este reto'),
      content: const Text(
        'No puedes eliminar este reto porque ya tiene un estudiante '
        'seleccionado. Puedes cerrarlo para que no reciba más postulaciones.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: const Text('Entendido'),
        ),
        if (estado?.puedeCerrar ?? true)
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Cerrar reto'),
          ),
      ],
    ),
  );
}

Future<bool?> _dialogoConfirmarEliminar(
  BuildContext context,
  int postulaciones,
) {
  return showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('¿Eliminar este reto?'),
      content: Text(
        postulaciones > 0
            ? 'Tiene $postulaciones postulaciones sin aceptar; se borrarán '
                'también. No se puede deshacer.'
            : 'Esta acción no se puede deshacer.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: () => Navigator.pop(d, true),
          child: const Text('Eliminar'),
        ),
      ],
    ),
  );
}

BuildContext _mostrarCarga(BuildContext context) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (d) => const PopScope(
      canPop: false,
      child: Center(child: CircularProgressIndicator()),
    ),
  );
  return context;
}
