import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Única lista de empresas del carrusel. Para agregar o quitar una, se cambia
/// una sola línea: (nombre legible, ruta del asset).
const List<(String, String)> kEmpresasCarrusel = <(String, String)>[
  ('Empresas Polar', 'assets/logos_empresas/polar.png'),
  ('Banesco', 'assets/logos_empresas/banesco.png'),
  ('Banco Mercantil', 'assets/logos_empresas/mercantil.png'),
  ('BBVA Provincial', 'assets/logos_empresas/provincial.png'),
  ('Digitel', 'assets/logos_empresas/digitel.png'),
  ('Movilnet', 'assets/logos_empresas/movilnet.png'),
  ('Farmatodo', 'assets/logos_empresas/farmatodo.png'),
  ('Locatel', 'assets/logos_empresas/locatel.png'),
  ('Plumrose', 'assets/logos_empresas/plumrose.png'),
  ('Cervecería Regional', 'assets/logos_empresas/regional.png'),
  ('Bancaribe', 'assets/logos_empresas/bancaribe.png'),
  ('Ron Santa Teresa', 'assets/logos_empresas/santateresa.png'),
];

/// Velocidad constante, en píxeles por segundo.
const double kVelocidadCarrusel = 45;

/// Los 12 PNG aún no están en `assets/logos_empresas/`. Mientras no estén,
/// el carrusel no se monta: no se pinta ningún logo falso ni hay 404.
/// Se pone en true cuando se copian los archivos y se recompila.
const bool kLogosEmpresasListos = false;

/// Duración del [AnimationController]. El desplazamiento se calcula como
/// `value * duración * velocidad`, así la velocidad no depende del ancho.
const int kDuracionCarruselSegundos = 100;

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
    if (!kLogosEmpresasListos) return;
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
    final anchoLogo = esEscritorio ? 150.0 : 110.0;
    final altoLogo = esEscritorio ? 56.0 : 44.0;
    final separacion = esEscritorio ? 48.0 : 32.0;
    final paso = anchoLogo + separacion;
    final mitad = (kEmpresasCarrusel.length / 2).ceil();
    final fila1 = kEmpresasCarrusel.sublist(0, mitad);
    final fila2 = kEmpresasCarrusel.sublist(mitad);
    final mover = !MediaQuery.disableAnimationsOf(context);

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
              final fila = (List<(String, String)> logos, bool aLaIzquierda) {
                final anchoConjunto = paso * logos.length;
                final repeticiones =
                    (ancho / anchoConjunto).ceil() + 2;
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
                              colorFilter: ColorFilter.mode(
                                Colors.black.withValues(alpha: 0.75),
                                BlendMode.srcIn,
                              ),
                              child: Image.asset(
                                logo.$2,
                                width: anchoLogo,
                                height: altoLogo,
                                fit: BoxFit.contain,
                                cacheWidth: esEscritorio ? 300 : 220,
                                semanticLabel: logo.$1,
                                errorBuilder: (_, __, ___) =>
                                    const SizedBox.shrink(),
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
                      child: UnconstrainedBox(
                        alignment: Alignment.centerLeft,
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (context, child) {
                            var dx = 0.0;
                            if (mover) {
                              final recorrido =
                                  _controller.value *
                                  kDuracionCarruselSegundos *
                                  kVelocidadCarrusel;
                              final d = recorrido % anchoConjunto;
                              dx = aLaIzquierda ? -d : d - anchoConjunto;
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
                  fila(fila1, true),
                  const SizedBox(height: 24),
                  fila(fila2, false),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
