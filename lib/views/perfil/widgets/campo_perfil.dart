import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Campo de formulario del perfil: etiqueta encima y caja blanca redondeada.
///
/// El error se muestra debajo, en rojo y con icono (no solo con color).
class CampoPerfil extends StatelessWidget {
  const CampoPerfil({
    super.key,
    required this.etiqueta,
    required this.child,
    this.ayuda,
    this.error,
    this.requerido = false,
  });

  final String etiqueta;
  final Widget child;
  final String? ayuda;
  final String? error;
  final bool requerido;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            text: etiqueta,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.navy900,
            ),
            children: [
              if (requerido)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(
                    color: AppColors.orange,
                    fontWeight: FontWeight.w800,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        child,
        if (error != null) ...[
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline, size: 15, color: AppColors.error),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  error!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ] else if (ayuda != null) ...[
          const SizedBox(height: 6),
          Text(
            ayuda!,
            style: const TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
          ),
        ],
      ],
    );
  }
}

/// Caja blanca con borde fino y radio 16, para meter dentro de un campo.
class CajaCampoPerfil extends StatelessWidget {
  const CajaCampoPerfil({super.key, required this.child, this.rellenar = true});

  final Widget child;
  final bool rellenar;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: rellenar ? AppColors.white : AppColors.cream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: child,
    );
  }
}
