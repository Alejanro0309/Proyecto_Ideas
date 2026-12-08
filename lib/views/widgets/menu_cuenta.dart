import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../controllers/logo_empresa_controller.dart';
import '../../../controllers/providers.dart';
import '../../../core/theme/app_colors.dart';
import 'cerrar_sesion.dart';

/// Avatar de la cuenta (inicial del usuario, o el logo de la empresa) que abre
/// un menú con el nombre, el correo, "Mi perfil" y "Cerrar sesión".
class MenuCuenta extends ConsumerWidget {
  const MenuCuenta({super.key, this.rutaPerfil});

  /// Ruta de "Mi perfil". Si es null se deduce del rol.
  final String? rutaPerfil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perfil = ref.watch(studentProfileProvider).valueOrNull;
    final esEmpresa = perfil?.esEmpresa == true;
    final logoUrl = esEmpresa ? ref.watch(logoEmpresaProvider).url : null;
    final nombre = (perfil?.fullName ?? '').trim();
    final correo = perfil?.email ?? '';

    return Semantics(
      label: 'Cuenta de ${nombre.isEmpty ? 'usuario' : nombre}',
      button: true,
      child: IconButton(
        tooltip: 'Cuenta',
        onPressed: () => _abrir(context, ref),
        icon: CircleAvatar(
          radius: 18,
          backgroundColor: AppColors.navy900,
          foregroundImage: logoUrl == null ? null : NetworkImage(logoUrl),
          onForegroundImageError: logoUrl == null ? null : (_, __) {},
          child: logoUrl == null
              ? Text(
                  _iniciales(nombre, correo),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                )
              : null,
        ),
      ),
    );
  }

  String _iniciales(String nombre, String correo) {
    final base = nombre.isEmpty ? correo.split('@').first : nombre;
    final partes = base
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0])
        .join()
        .toUpperCase();
    return partes.isEmpty ? '?' : partes;
  }

  Future<void> _abrir(BuildContext context, WidgetRef ref) async {
    final perfil = ref.read(studentProfileProvider).valueOrNull;
    final nombre = (perfil?.fullName ?? '').trim();
    final correo = perfil?.email ?? '';
    final ruta = rutaPerfil ??
        (perfil?.esEmpresa == true ? '/empresa/perfil' : '/profile');

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nombre.isEmpty ? 'Mi cuenta' : nombre,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy900,
                    ),
                  ),
                  if (correo.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      correo,
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.inkMuted),
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Mi perfil'),
              onTap: () {
                Navigator.pop(sheetContext);
                context.go(ruta);
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Cerrar sesión'),
              onTap: () {
                Navigator.pop(sheetContext);
                cerrarSesion(context, ref);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
