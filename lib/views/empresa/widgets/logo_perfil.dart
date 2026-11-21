import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../controllers/logo_empresa_controller.dart';
import '../../../controllers/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validar_imagen.dart';
import '../../widgets/app_snack.dart';
import '../../widgets/empresa_logo_view.dart';

/// Franja + avatar + botones del logo, dentro de la tarjeta "Perfil de empresa".
///
/// Una sola imagen a la vez: subir otra la reemplaza. No hay selección múltiple.
class LogoPerfilSection extends ConsumerWidget {
  const LogoPerfilSection({super.key});

  static const double _altoFranja = 96;
  static const double _ladoAvatar = 112;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(logoEmpresaProvider);
    final perfil = ref.watch(studentProfileProvider).valueOrNull;
    final nombre = (perfil?.firstName ?? '').trim();
    final tipo = (perfil?.tipoEmpresa ?? '').trim();

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Franja de marca (crema -> amarillo suave).
          Container(
            height: _altoFranja,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.cream, AppColors.yellowSoft],
              ),
            ),
          ),
          Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 72, 20, 20),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final esMovil = constraints.maxWidth < 600;
                    final datos = Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: esMovil
                          ? CrossAxisAlignment.center
                          : CrossAxisAlignment.start,
                      children: [
                        Text(
                          nombre.isEmpty ? 'Mi empresa' : nombre,
                          textAlign: esMovil ? TextAlign.center : TextAlign.start,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.navy900,
                          ),
                        ),
                        if (tipo.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.yellowSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              tipo,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.amberText,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        _BotonesLogo(esMovil: esMovil),
                        const SizedBox(height: 10),
                        Text(
                          'PNG, JPG o WebP · máx. 2 MB · mejor si es cuadrado '
                          '(512x512)',
                          textAlign:
                              esMovil ? TextAlign.center : TextAlign.start,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ],
                    );
                    return esMovil
                        ? Center(child: datos)
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(width: _ladoAvatar + 16),
                              Expanded(child: datos),
                            ],
                          );
                  },
                ),
              ),
              // Avatar: sobresale la mitad por debajo de la franja.
              // OJO: el Stack empieza DEBAJO de la franja, así que hay que
              // subirlo media altura (negativa) para que la cubra.
              Positioned(
                top: -_ladoAvatar / 2,
                left: 0,
                right: 0,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return Padding(
                      padding: EdgeInsets.only(
                        left: constraints.maxWidth >= 600
                            ? 20
                            : (constraints.maxWidth - _ladoAvatar) / 2,
                      ),
                      child: Align(
                        alignment: constraints.maxWidth >= 600
                            ? Alignment.centerLeft
                            : Alignment.center,
                        child: _Avatar(
                          url: estado.url,
                          nombreEmpresa: nombre,
                          subiendo: estado.subiendo,
                          onCambiar: () => _seleccionarLogo(context, ref),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Recuadro blanco 112x112 con el logo y la insignia naranja.
class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.url,
    required this.nombreEmpresa,
    required this.subiendo,
    required this.onCambiar,
  });

  final String? url;
  final String nombreEmpresa;
  final bool subiendo;
  final VoidCallback onCambiar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Cambiar logo de $nombreEmpresa',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 112,
            height: 112,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.line),
              boxShadow: const [AppColors.softShadow],
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: EmpresaLogoView(
                    url: url,
                    nombreEmpresa: nombreEmpresa,
                    tamano: 96,
                    radio: 14,
                    borde: Border.all(color: AppColors.line),
                  ),
                ),
                if (subiendo)
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0x66FFFFFF),
                        borderRadius: BorderRadius.all(Radius.circular(14)),
                      ),
                      child: Center(
                        child: SizedBox(
                          width: 26,
                          height: 26,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.orange,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Insignia: también abre el selector.
          Positioned(
            right: -6,
            bottom: -6,
            child: Material(
              color: AppColors.orange,
              shape: const CircleBorder(),
              elevation: 2,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: subiendo ? null : onCambiar,
                child: const Padding(
                  padding: EdgeInsets.all(9),
                  child: Icon(
                    Icons.photo_camera,
                    size: 18,
                    color: AppColors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BotonesLogo extends ConsumerWidget {
  const _BotonesLogo({required this.esMovil});

  final bool esMovil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(logoEmpresaProvider);
    final ocupado = estado.subiendo || estado.cargando;

    final principales = estado.tieneLogo
        ? [
            OutlinedButton.icon(
              onPressed: ocupado ? null : () => _seleccionarLogo(context, ref),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Cambiar logo'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.navy900,
                minimumSize: const Size.fromHeight(44),
                side: const BorderSide(color: AppColors.line),
              ),
            ),
            TextButton(
              onPressed: ocupado ? null : () => _confirmarQuitar(context, ref),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.inkMuted,
                minimumSize: const Size.fromHeight(40),
              ),
              child: const Text('Quitar logo'),
            ),
          ]
        : [
            FilledButton.icon(
              onPressed: ocupado ? null : () => _seleccionarLogo(context, ref),
              icon: const Icon(Icons.upload_outlined, size: 18),
              label: const Text('Subir logo'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: AppColors.white,
                minimumSize: const Size.fromHeight(44),
              ),
            ),
          ];

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      alignment: esMovil ? WrapAlignment.center : WrapAlignment.start,
      children: principales,
    );
  }
}

// ── Flujo de subida ──────────────────────────────────────────────────────

/// Abre la galería (UNA sola imagen), valida, pide vista previa y sube.
Future<void> _seleccionarLogo(BuildContext context, WidgetRef ref) async {
  if (ref.read(logoEmpresaProvider).subiendo) return;

  final ImagePicker picker = ImagePicker();
  final XFile? archivo;
  try {
    archivo = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 90,
    );
  } catch (e) {
    debugPrint('[logo-perfil] no se pudo abrir la galería: $e');
    if (!context.mounted) return;
    AppSnack.error(context, 'No pudimos abrir la galería. Revisa el permiso.');
    return;
  }
  // Cancelado por el usuario: no pasa nada.
  if (archivo == null) return;

  final Uint8List bytes;
  try {
    bytes = await archivo.readAsBytes();
  } catch (e) {
    debugPrint('[logo-perfil] no se pudo leer el archivo: $e');
    if (context.mounted) {
      AppSnack.error(context, 'No pudimos leer la imagen.');
    }
    return;
  }
  if (!context.mounted) return;

  final validacion = await ValidadorImagen.validar(bytes);
  if (!context.mounted) return;
  if (!validacion.esValido) {
    AppSnack.error(context, validacion.error ?? 'La imagen no es válida.');
    return;
  }

  // Vista previa antes de subir.
  final usar = await _dialogoVistaPrevia(context, bytes);
  if (usar != true) return;
  if (!context.mounted) return;

  final ok = await ref
      .read(logoEmpresaProvider.notifier)
      .subir(bytes, validacion.tipo!);
  if (!context.mounted) return;
  final estado = ref.read(logoEmpresaProvider);
  if (ok) {
    AppSnack.exito(context, 'Logo actualizado');
  } else {
    AppSnack.error(
      context,
      estado.error ?? 'No pudimos subir el logo.',
    );
  }
}

Future<void> _confirmarQuitar(BuildContext context, WidgetRef ref) async {
  final confirmar = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('¿Quitar el logo?'),
      content:
          const Text('Los estudiantes verán las iniciales de tu empresa.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: () => Navigator.pop(d, true),
          child: const Text('Quitar'),
        ),
      ],
    ),
  );
  if (confirmar != true || !context.mounted) return;

  final ok = await ref.read(logoEmpresaProvider.notifier).quitar();
  if (!context.mounted) return;
  final estado = ref.read(logoEmpresaProvider);
  if (ok) {
    AppSnack.exito(context, 'Logo quitado');
  } else {
    AppSnack.error(
      context,
      estado.error ?? 'No pudimos quitar el logo.',
    );
  }
}

/// Muestra cómo se verá: dentro de una tarjeta de Explorar retos y como avatar.
Future<bool?> _dialogoVistaPrevia(
  BuildContext context,
  Uint8List bytes,
) {
  return showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('Vista previa del logo'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('En una tarjeta de Explorar retos:'),
          const SizedBox(height: 8),
          Container(
            width: 260,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.line),
            ),
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.navy900,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Tecnología',
                    style: TextStyle(fontSize: 11, color: AppColors.white),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Título del reto',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy900,
                  ),
                ),
                const SizedBox(height: 8),
                // Panel del logo (el mismo que usará Explorar retos).
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    height: 96,
                    width: double.infinity,
                    color: AppColors.cream,
                    padding: const EdgeInsets.all(10),
                    child: Image.memory(
                      bytes,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text('Como avatar:'),
          const SizedBox(height: 8),
          Container(
            width: 64,
            height: 64,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.line),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: Image.memory(
                bytes,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.success),
          onPressed: () => Navigator.pop(d, true),
          child: const Text('Usar este logo'),
        ),
      ],
    ),
  );
}


