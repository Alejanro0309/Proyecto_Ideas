import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../core/theme/app_colors.dart';

/// Categoría de un mensaje de la app.
///
/// UN solo sistema para todos los avisos: éxito verde, error rojo, aviso
/// ámbar e informativo azul marino. No se usa `ScaffoldMessenger.showSnackBar`
/// directo en ninguna vista (hay un test que lo prohíbe): siempre por aquí.
enum AppSnackTipo { exito, error, aviso, info }

/// Colores fijos del sistema de mensajes. No dependen del tema para que el
/// significado (logrado / fallado / precaución) no cambie nunca.
abstract final class AppSnackColors {
  static const exito = Color(0xFF15803D);
  static const error = Color(0xFFB91C1C);
  static const aviso = Color(0xFFB45309);
  static const info = AppColors.infoText;
}

abstract final class AppSnack {
  static const _fondo = <AppSnackTipo, Color>{
    AppSnackTipo.exito: AppSnackColors.exito,
    AppSnackTipo.error: AppSnackColors.error,
    AppSnackTipo.aviso: AppSnackColors.aviso,
    AppSnackTipo.info: AppSnackColors.info,
  };

  static const _icono = <AppSnackTipo, IconData>{
    AppSnackTipo.exito: Icons.check_circle_outline,
    AppSnackTipo.error: Icons.error_outline,
    AppSnackTipo.aviso: Icons.warning_amber_rounded,
    AppSnackTipo.info: Icons.info_outline,
  };

  static const _duracion = <AppSnackTipo, Duration>{
    AppSnackTipo.exito: Duration(seconds: 3),
    AppSnackTipo.error: Duration(seconds: 5),
    AppSnackTipo.aviso: Duration(seconds: 4),
    AppSnackTipo.info: Duration(seconds: 4),
  };

  /// Muestra UN solo mensaje: el nuevo reemplaza al anterior.
  static void mostrar(
    BuildContext context,
    String mensaje, {
    AppSnackTipo tipo = AppSnackTipo.info,
    String? accionLabel,
    VoidCallback? accion,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    // Un solo mensaje a la vez: el nuevo reemplaza al anterior.
    messenger.hideCurrentSnackBar();
    // Lectura por accesibilidad.
    SemanticsService.announce(mensaje, TextDirection.ltr);

    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(_icono[tipo], color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                mensaje,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ],
        ),
        backgroundColor: _fondo[tipo],
        behavior: SnackBarBehavior.floating,
        duration: _duracion[tipo] ?? const Duration(seconds: 4),
        // Deslizable para cerrar.
        dismissDirection: DismissDirection.horizontal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        // Flotante, sobre la barra inferior y el teclado.
        margin: EdgeInsets.fromLTRB(
          12,
          0,
          12,
          12 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        action: accionLabel == null || accion == null
            ? (tipo == AppSnackTipo.error
                  ? SnackBarAction(
                      label: 'Cerrar',
                      textColor: Colors.white,
                      onPressed: messenger.hideCurrentSnackBar,
                    )
                  : null)
            : SnackBarAction(
                label: accionLabel,
                textColor: Colors.white,
                onPressed: accion,
              ),
      ),
    );
  }

  static void exito(BuildContext context, String mensaje) =>
      mostrar(context, mensaje, tipo: AppSnackTipo.exito);

  static void error(BuildContext context, String mensaje) =>
      mostrar(context, mensaje, tipo: AppSnackTipo.error);

  static void aviso(BuildContext context, String mensaje) =>
      mostrar(context, mensaje, tipo: AppSnackTipo.aviso);

  static void info(BuildContext context, String mensaje) =>
      mostrar(context, mensaje, tipo: AppSnackTipo.info);
}

/// Banner dentro de pantalla con el mismo código de color que los mensajes.
class AppBanner extends StatelessWidget {
  const AppBanner({
    super.key,
    required this.mensaje,
    this.tipo = AppSnackTipo.error,
  });

  const AppBanner.error(this.mensaje, {super.key})
      : tipo = AppSnackTipo.error;

  const AppBanner.exito(this.mensaje, {super.key})
      : tipo = AppSnackTipo.exito;

  const AppBanner.aviso(this.mensaje, {super.key})
      : tipo = AppSnackTipo.aviso;

  const AppBanner.info(this.mensaje, {super.key}) : tipo = AppSnackTipo.info;

  final String mensaje;
  final AppSnackTipo tipo;

  @override
  Widget build(BuildContext context) {
    final color = switch (tipo) {
      AppSnackTipo.exito => AppSnackColors.exito,
      AppSnackTipo.error => AppSnackColors.error,
      AppSnackTipo.aviso => AppSnackColors.aviso,
      AppSnackTipo.info => AppSnackColors.info,
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            switch (tipo) {
              AppSnackTipo.exito => Icons.check_circle_outline,
              AppSnackTipo.error => Icons.error_outline,
              AppSnackTipo.aviso => Icons.warning_amber_rounded,
              AppSnackTipo.info => Icons.info_outline,
            },
            size: 18,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              mensaje,
              style: TextStyle(fontSize: 13, color: color, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}
