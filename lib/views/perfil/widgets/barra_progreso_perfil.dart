import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Barra de progreso del perfil: relleno naranja sobre pista naranja muy suave,
/// con el porcentaje a la derecha en naranja y negrita.
class BarraProgresoPerfil extends StatelessWidget {
  const BarraProgresoPerfil({
    super.key,
    required this.valor,
    this.altura = 10,
    this.animar = true,
    this.mostrarSinPorcentaje = false,
    this.duration = const Duration(milliseconds: 450),
  });

  /// 0 a 100.
  final int valor;
  final double altura;
  final bool animar;

  /// true → no dibuja el "$v%" a la derecha.
  final bool mostrarSinPorcentaje;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final v = valor.clamp(0, 100);
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: EndTween(0, v / 100),
              duration: animar ? duration : Duration.zero,
              curve: Curves.easeOutCubic,
              builder: (context, progreso, _) => LinearProgressIndicator(
                value: progreso,
                minHeight: altura,
                backgroundColor: AppColors.orange.withValues(alpha: 0.16),
                valueColor: const AlwaysStoppedAnimation(AppColors.orange),
              ),
            ),
          ),
        ),
        if (!mostrarSinPorcentaje) ...[
          const SizedBox(width: 10),
          SizedBox(
            width: 46,
            child: Text(
              '$v%',
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.orange,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// `Tween` que anima de un valor inicial fijo al valor final.
class EndTween extends Tween<double> {
  EndTween(double inicio, double fin) : super(begin: inicio, end: fin);
}
