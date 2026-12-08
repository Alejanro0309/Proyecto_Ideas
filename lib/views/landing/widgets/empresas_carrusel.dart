import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Única lista de logos del carrusel. Para agregar o quitar uno se cambia una
/// sola línea: (nombre legible, ruta del asset).
const List<(String, String)> kEmpresasCarrusel = <(String, String)>[
  ('Bone Appétit', 'assets/images/bone_appetit.png'),
  ('Universidad Metropolitana', 'assets/images/unimet.png'),
  ('Legadoteca', 'assets/images/legadoteca.png'),
];

/// Proporción del logo de Bone Appétit (1265x722).
const double kProporcionLogoCarrusel = 1.752;

/// Velocidad constante, en píxeles por segundo.
const double kVelocidadCarrusel = 45;

/// Los PNG están en `assets/images/`.
const bool kLogosEmpresasListos = true;

/// La app se publica en web; en los tests de VM las filas quedan quietas para
/// que `pumpAndSettle` pueda terminar.
const bool kAnimarCarrusel = kIsWeb && kLogosEmpresasListos;

/// Duración del [AnimationController]. El desplazamiento se calcula como
/// `value * duración * velocidad`, así la velocidad no depende del ancho.
const int kDuracionCarruselSegundos = 100;

/// Escala de grises real (luminancia) con opacidad 0.75. A diferencia de
/// `BlendMode.srcIn`, conserva el dibujo interno del logo en vez de pintar de
/// un solo tono todo lo opaco.
const List<double> kFiltroGrisCarrusel = <double>[
  0.299,
  0.587,
  0.114,
  0.0,
  0.0,
  0.299,
  0.587,
  0.114,
  0.0,
  0.0,
  0.299,
  0.587,
  0.114,
  0.0,
  0.0,
  0.0,
  0.0,
  0.0,
  0.75,
  0.0,
];

/// Carrusel de dos filas en direcciones opuestas para la landing.
class EmpresasCarrusel extends StatefulWidget {
  const EmpresasCarrusel({super.key});

  @override
  State<EmpresasCarrusel> createState() => _EmpresasCarruselState();
}

class _EmpresasCarruselState extends State<EmpresasCarrusel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    // UN solo controlador para las dos filas.
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: kDuracionCarruselSegundos),
    );
    if (!kAnimarCarrusel) return;
    _controller.repeat();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final empresa in kEmpresasCarrusel) {
        precacheImage(AssetImage(empresa.$2), context);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!kLogosEmpresasListos || kEmpresasCarrusel.isEmpty) {
      return const SizedBox.shrink();
    }

    final esEscritorio = MediaQuery.sizeOf(context).width >= 900;
    final altoLogo = esEscritorio ? 64.0 : 48.0;
    final anchoLogo = altoLogo * kProporcionLogoCarrusel;
    final separacion = esEscritorio ? 160.0 : 110.0;
    final paso = anchoLogo + separacion;
    final fila1 = kEmpresasCarrusel;
    // Fila 2: logo segundo primero, luego el primero (dirección opuesta y
    // desfasada medio conjunto respecto a la fila 1).
    final fila2 = kEmpresasCarrusel.length > 1
        ? <(String, String)>[
            ...kEmpresasCarrusel.sublist((kEmpresasCarrusel.length / 2).ceil()),
            ...kEmpresasCarrusel.sublist(
                0, (kEmpresasCarrusel.length / 2).ceil()),
          ]
        : kEmpresasCarrusel;
    final mover = kAnimarCarrusel && !MediaQuery.disableAnimationsOf(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Talento joven para empresas venezolanas',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.navy900,
              ),
            ),
          ),
          const SizedBox(height: 28),
          LayoutBuilder(
            builder: (context, constraints) {
              final ancho = constraints.maxWidth;
              final fila = (
                List<(String, String)> logos,
                bool aLaIzquierda,
                double desfase,
              ) {
                final anchoConjunto = paso * logos.length;
                final repeticiones = (ancho / anchoConjunto).ceil() + 2;
                final contenido = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var r = 0; r < repeticiones; r++)
                      for (final logo in logos)
                        SizedBox(
                          width: paso,
                          height: altoLogo,
                          child: Padding(
                            padding: EdgeInsets.only(right: separacion),
                            child: ColorFiltered(
                              colorFilter: const ColorFilter.matrix(
                                kFiltroGrisCarrusel,
                              ),
                              child: Image.asset(
                                logo.$2,
                                width: anchoLogo,
                                height: altoLogo,
                                fit: BoxFit.contain,
                                cacheWidth: esEscritorio ? 300 : 220,
                                semanticLabel: logo.$1,
                                errorBuilder: (_, error, __) {
                                  debugPrint(
                                      'Logo no cargó: ${logo.$2} -> $error');
                                  return const SizedBox.shrink();
                                },
                              ),
                            ),
                          ),
                        ),
                  ],
                );

                return SizedBox(
                  width: ancho,
                  height: altoLogo,
                  child: ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.black,
                        Colors.black,
                        Colors.transparent,
                      ],
                      stops: [0, 0.09, 0.91, 1],
                    ).createShader(bounds),
                    blendMode: BlendMode.dstIn,
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.centerLeft,
                        maxWidth: double.infinity,
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (context, child) {
                            var dx = 0.0;
                            if (mover) {
                              final recorrido = _controller.value *
                                  kDuracionCarruselSegundos *
                                  kVelocidadCarrusel;
                              final d = recorrido % anchoConjunto;
                              dx = aLaIzquierda ? -d : d - anchoConjunto;
                              dx += desfase;
                            }
                            return Transform.translate(
                              offset: Offset(dx, 0),
                              child: child,
                            );
                          },
                          child: RepaintBoundary(child: contenido),
                        ),
                      ),
                    ),
                  ),
                );
              };

              return Column(
                children: [
                  fila(fila1, true, 0),
                  const SizedBox(height: 24),
                  // Media separación de desfase para que no queden en columnas.
                  fila(fila2, false, -separacion / 2),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
