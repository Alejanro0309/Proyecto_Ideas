import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/breakpoints.dart';
import '../../widgets/adaptive_nav.dart';

/// Layout con barra de navegación para las pantallas internas (explorar
/// retos y detalle de reto).
///
/// Incluye las 4 pestañas (Panel, Retos, Currículum, Perfil), marca "Retos"
/// como activa (detalle_reto_fullstack.md, 2.2) y el botón rojizo de cerrar
/// sesión con confirmación.
class RetosLayout extends ConsumerWidget {
  const RetosLayout({super.key, required this.child, this.currentIndex = 1});
  final Widget child;

  /// Pestaña que aparece marcada como activa en la barra.
  final int currentIndex;

  static const _destinations = [
    AdaptiveNavDestination(
      label: 'Panel',
      icon: Icons.space_dashboard_outlined,
      path: '/panel',
    ),
    AdaptiveNavDestination(
      label: 'Retos',
      icon: Icons.emoji_events_outlined,
      path: '/retos',
    ),
    AdaptiveNavDestination(
      label: 'Currículum',
      icon: Icons.work_outline,
      path: '/curriculum',
    ),
    AdaptiveNavDestination(
      label: 'Perfil',
      icon: Icons.person_outline,
      path: '/profile',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final esCompacto = Breakpoints.deContexto(context) == TipoPantalla.compacto;

    void ir(int i) {
      if (i < 0 || i >= _destinations.length) return;
      context.go(_destinations[i].path);
    }

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: Column(
        children: [
          if (esCompacto)
            const BarraSuperiorCompacta()
          else
            SafeArea(
              bottom: false,
              child: AdaptiveNav(
                destinations: _destinations,
                // "Retos" es el segundo destino: índice 1.
                currentIndex: currentIndex,
                onDestinationSelected: ir,
              ),
            ),
          Expanded(child: child),
        ],
      ),
      bottomNavigationBar: esCompacto
          ? NavInferior(
              destinations: _destinations,
              currentIndex: currentIndex,
              onDestinationSelected: ir,
            )
          : null,
    );
  }
}
