import 'package:flutter/material.dart';

/// Logo oficial de RUMBO: PNG horizontal (3:1) con el eslogan y fondo blanco.
///
/// `pill` lo envuelve en una píldora blanca para que las letras azul marino
/// se lean sobre fondos oscuros.
class RumboLogo extends StatelessWidget {
  const RumboLogo({super.key, this.pill = false, this.height = 28});

  static const String assetRuta =
      'assets/images/RUMBO_logo_opcion_2_eslogan.png';

  /// true → píldora blanca (fondos oscuros / barras superiores).
  final bool pill;

  /// Altura del logo. El ancho sale de la proporción 3:1 del archivo.
  final double height;

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      assetRuta,
      height: height,
      width: height * 3,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: 'RUMBO',
    );

    if (!pill) return logo;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
      ),
      child: logo,
    );
  }
}


