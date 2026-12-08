import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config/router/rutas.dart';
import '../../controllers/auth_controller.dart';
import '../../core/theme/app_colors.dart';

/// Confirmación de cierre de sesión. Devuelve true si el usuario confirma.
Future<bool> confirmarCerrarSesion(BuildContext context) async {
  final salir = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('¿Cerrar sesión?'),
      content: const Text(
        'Tendrás que volver a ingresar con tu correo y contraseña.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Salir'),
        ),
      ],
    ),
  );
  return salir == true;
}

/// Cierra la sesión y lleva a la landing (sin "atrás" posible).
///
/// `AuthSessionSync` limpia los providers con datos del usuario al cambiar el
/// estado de autenticación y `RealtimeSync` cierra sus canales.
Future<void> cerrarSesion(BuildContext context, WidgetRef ref) async {
  if (!await confirmarCerrarSesion(context)) return;
  await ref.read(authControllerProvider.notifier).signOut();
  if (!context.mounted) return;
  context.go(AppRoutes.landing);
}
