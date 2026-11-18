import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/breakpoints.dart';
import '../../widgets/adaptive_nav.dart';

/// Barra superior de la landing: logo en píldora, enlaces y "Ingresar".
class LandingTopNav extends SliverPersistentHeaderDelegate {
  LandingTopNav({
    required this.scrollController,
    required this.destinations,
    required this.onNavTap,
    required this.logo,
  });
  final ScrollController scrollController;
  final List<AdaptiveNavDestination> destinations;
  final ValueChanged<int> onNavTap;
  final Widget logo;

  @override
  double get minExtent => 72;

  @override
  double get maxExtent => 72;

  bool get _isScrolled {
    return scrollController.hasClients && scrollController.offset > 8;
  }

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final width = MediaQuery.sizeOf(context).width;
    // Un solo punto de verdad: la barra completa solo en escritorio. En una
    // tabla de 844 en horizontal la barra compacta es la correcta.
    final showFullNav = Breakpoints.deAncho(width) == TipoPantalla.ancho;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cream,
        border: Border(
          bottom: BorderSide(
            color: _isScrolled || overlapsContent
                ? AppColors.line
                : Colors.transparent,
          ),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal:
                  Breakpoints.deAncho(width) == TipoPantalla.compacto ? 12 : 20,
            ),
            child: SizedBox(
              height: 72,
              child: LayoutBuilder(
                builder: (context, c) {
                  final ancho = c.maxWidth;
                  final compacto =
                      Breakpoints.deAncho(width) == TipoPantalla.compacto;
                  // El logo se encoge solo cuando falta sitio; no reserva
                  // espacio que no usa (así la barra completa sí cabe).
                  final logoAncho =
                      (ancho * (compacto ? 0.30 : 0.16)).clamp(84.0, 150.0);
                  return Row(
                    children: [
                      SizedBox(
                        width: logoAncho,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: logo,
                        ),
                      ),
                      if (showFullNav) ...[
                        const SizedBox(width: 24),
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < destinations.length; i++)
                                Flexible(
                                  child: TextButton(
                                    onPressed: () => onNavTap(i),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppColors.navy900,
                                      textStyle: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      minimumSize: const Size(0, 48),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                    ),
                                    child: Text(
                                      destinations[i].label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ] else
                        const Spacer(),
                      // En móvil: logo + Ingresar + menú.
                      SizedBox(
                        height: 40,
                        child: FilledButton(
                          onPressed: () => onNavTap(0),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.navy900,
                            foregroundColor: AppColors.white,
                            shape: const StadiumBorder(),
                            padding: EdgeInsets.symmetric(
                                horizontal: compacto ? 14 : 20),
                            textStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('Ingresar'),
                        ),
                      ),
                      if (!showFullNav) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Menú',
                          icon:
                              const Icon(Icons.menu, color: AppColors.navy900),
                          onPressed: () => _openMenu(context),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openMenu(BuildContext context) {
    showModalBottomSheet<void>(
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
            for (var i = 0; i < destinations.length; i++)
              ListTile(
                title: Text(destinations[i].label),
                onTap: () {
                  Navigator.pop(sheetContext);
                  onNavTap(i);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant LandingTopNav oldDelegate) =>
      oldDelegate.destinations != destinations ||
      oldDelegate.logo != logo ||
      _isScrolled != oldDelegate._isScrolled;
}
