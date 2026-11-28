import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logos.dart';
import '../../core/theme/app_colors.dart';
import '../../controllers/reto_logos_controller.dart';
import 'empresa_logo_view.dart';

/// Altos del panel del logo.
const double kPanelLogoAltoEscritorio = 176;
const double kPanelLogoAltoMovil = 136;

/// Panel del logo que va dentro de las tarjetas de Explorar retos.
///
/// Lee del caché SOLO la entrada de su reto (`select`), así que cargar los
/// logos de otra tarjeta no reconstruye esta.
/// Fondo BLANCO con borde fino: los JPG con fondo blanco se mezclan con el
/// panel en vez de parecer un recuadro dentro de otro.
class RetoLogoPanel extends ConsumerWidget {
  const RetoLogoPanel({
    super.key,
    required this.retoId,
    required this.empresaNombre,
  });

  final String retoId;
  final String empresaNombre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Lee del caché SOLO la URL de su reto (`select`).
    final url = ref.watch(retoLogosProvider.select((l) => l.urlDe(retoId)));
    final movil = MediaQuery.sizeOf(context).width < 600;
    final alto = movil ? kPanelLogoAltoMovil : kPanelLogoAltoEscritorio;

    return Container(
      height: alto,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      padding: const EdgeInsets.all(16),
      // SizedBox.expand: el logo (o su placeholder) ocupa TODO el panel, así
      // la tarjeta mide igual con o sin logo y no quedan márgenes vacíos.
      child: SizedBox.expand(
        child: url == null
            ? _PlaceholderLogo(
                nombreEmpresa: empresaNombre,
                alto: alto - 32,
              )
            : EmpresaLogoView(
                key: ValueKey('logo-$retoId'),
                url: url,
                nombreEmpresa: empresaNombre,
                tamano: alto - 32,
                radio: 10,
                cacheWidth: ((alto - 32) * 2).round(),
                cacheHeight: ((alto - 32) * 2).round(),
              ),
      ),
    );
  }
}

/// Placeholder bonito: círculo amarillo suave de 96 px con las iniciales en
/// azul marino y, debajo, el nombre de la empresa en gris pequeño.
class _PlaceholderLogo extends StatelessWidget {
  const _PlaceholderLogo({required this.nombreEmpresa, required this.alto});

  final String nombreEmpresa;
  final double alto;

  @override
  Widget build(BuildContext context) {
    final iniciales = inicialesEmpresa(nombreEmpresa);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Flexible: con el texto del sistema grande el circulo encoge en vez
        // de desbordar el panel.
        Flexible(
          child: Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(
              color: AppColors.yellowSoft,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: iniciales.isEmpty
                  ? const Icon(
                      Icons.business_outlined,
                      size: 40,
                      color: AppColors.navy900,
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        iniciales,
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy900,
                          height: 1,
                        ),
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Flexible(
          child: Text(
            nombreEmpresa,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.inkMuted,
            ),
          ),
        ),
      ],
    );
  }
}

/// Recuadro blanco con el logo de la empresa, para el detalle del reto.
class RetoLogoAvatar extends ConsumerWidget {
  const RetoLogoAvatar({
    super.key,
    required this.retoId,
    required this.empresaNombre,
    required this.lado,
    this.radio = 16,
  });

  final String retoId;
  final String empresaNombre;
  final double lado;
  final double radio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(retoLogosProvider.select((l) => l.urlDe(retoId)));

    return Container(
      width: lado,
      height: lado,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(radio),
        border: Border.all(color: AppColors.line),
        boxShadow: const [AppColors.softShadow],
      ),
      child: url == null
          ? _AvatarPlaceholder(nombreEmpresa: empresaNombre, lado: lado - 12)
          : EmpresaLogoView(
              key: ValueKey('avatar-$retoId'),
              url: url,
              nombreEmpresa: empresaNombre,
              tamano: lado - 12,
              radio: radio - 4,
              cacheWidth: (lado * 2).round(),
              cacheHeight: (lado * 2).round(),
            ),
    );
  }
}

/// Placeholder del avatar: círculo con las iniciales.
class _AvatarPlaceholder extends StatelessWidget {
  const _AvatarPlaceholder({required this.nombreEmpresa, required this.lado});

  final String nombreEmpresa;
  final double lado;

  @override
  Widget build(BuildContext context) {
    final iniciales = inicialesEmpresa(nombreEmpresa);
    return Container(
      width: lado,
      height: lado,
      decoration: const BoxDecoration(
        color: AppColors.yellowSoft,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: iniciales.isEmpty
            ? Icon(
                Icons.business_outlined,
                size: lado * 0.4,
                color: AppColors.navy900,
              )
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  iniciales,
                  style: TextStyle(
                    fontSize: lado * 0.38,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy900,
                    height: 1,
                  ),
                ),
              ),
      ),
    );
  }
}
