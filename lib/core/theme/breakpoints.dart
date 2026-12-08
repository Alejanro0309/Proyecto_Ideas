import 'package:flutter/widgets.dart';

/// Tipo de pantalla según el ancho. Es la ÚNICA fuente de verdad para las
/// decisiones de layout: ningún widget compara con un número suelto.
///
/// - compacto: teléfono (< 600)
/// - medio: tableta (600 a 1023)
/// - ancho: escritorio (>= 1024)
enum TipoPantalla { compacto, medio, ancho }

class Breakpoints {
  const Breakpoints._();

  static const double topeCompacto = 600;
  static const double topeMedio = 1024;

  static TipoPantalla deAncho(double ancho) {
    if (ancho < topeCompacto) return TipoPantalla.compacto;
    if (ancho < topeMedio) return TipoPantalla.medio;
    return TipoPantalla.ancho;
  }

  static TipoPantalla deContexto(BuildContext context) =>
      deAncho(MediaQuery.sizeOf(context).width);
}
