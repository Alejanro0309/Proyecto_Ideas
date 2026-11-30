import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'menu_cuenta.dart';
import 'rumbo_logo.dart';

/// Destinos de la navegación adaptativa.
class AdaptiveNavDestination {
  const AdaptiveNavDestination({
    required this.label,
    required this.icon,
    required this.path,
  });
  final String label;
  final IconData icon;
  final String path;
}

/// Barra SUPERIOR (tableta y escritorio): logo, destinos y menú de cuenta.
///
/// En compacto se usan [BarraSuperiorCompacta] + [NavInferior].
class AdaptiveNav extends StatelessWidget {
  const AdaptiveNav({
    super.key,
    required this.destinations,
    required this.currentIndex,
    required this.onDestinationSelected,
    this.badgeIndex,
    this.badgeCount = 0,
  });

  final List<AdaptiveNavDestination> destinations;
  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;
  final int? badgeIndex;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.cream,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                const RumboLogo(pill: true, universidad: true),
                const SizedBox(width: 24),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < destinations.length; i++)
                        Flexible(
                          child: _NavPill(
                            destination: destinations[i],
                            selected: i == currentIndex,
                            onTap: () => onDestinationSelected(i),
                            badge: badgeIndex == i && badgeCount > 0,
                            badgeCount: badgeCount,
                          ),
                        ),
                    ],
                  ),
                ),
                const MenuCuenta(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Barra superior para compacto: logo a la izquierda y menú de cuenta a la
/// derecha. Los destinos van en [NavInferior].
class BarraSuperiorCompacta extends StatelessWidget {
  const BarraSuperiorCompacta({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.cream,
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              const SizedBox(width: 16),
              const RumboLogo(pill: true, universidad: true),
              const Spacer(),
              const MenuCuenta(),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// Barra INFERIOR (compacto): los 4 destinos del rol.
class NavInferior extends StatelessWidget {
  const NavInferior({
    super.key,
    required this.destinations,
    required this.currentIndex,
    required this.onDestinationSelected,
    this.badgeIndex,
    this.badgeCount = 0,
  });

  final List<AdaptiveNavDestination> destinations;
  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;
  final int? badgeIndex;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      backgroundColor: AppColors.white,
      indicatorColor: AppColors.yellowSoft,
      surfaceTintColor: AppColors.white,
      elevation: 0,
      height: 68,
      selectedIndex: currentIndex,
      onDestinationSelected: onDestinationSelected,
      destinations: [
        for (var i = 0; i < destinations.length; i++)
          NavigationDestination(
            icon: _icono(destinations[i], false, i),
            selectedIcon: _icono(destinations[i], true, i),
            label: destinations[i].label,
          ),
      ],
    );
  }

  Widget _icono(AdaptiveNavDestination d, bool seleccionado, int i) {
    final icon = Icon(
      d.icon,
      color: seleccionado ? AppColors.navy900 : AppColors.inkMuted,
    );
    if (badgeIndex != i || badgeCount <= 0) return icon;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        icon,
        Positioned(
          right: -6,
          top: -4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: AppColors.orange,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$badgeCount',
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NavPill extends StatelessWidget {
  const _NavPill({
    required this.destination,
    required this.selected,
    required this.onTap,
    this.badge = false,
    this.badgeCount = 0,
  });
  final AdaptiveNavDestination destination;
  final bool selected;
  final bool badge;
  final int badgeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.yellowSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                destination.icon,
                size: 16,
                color: selected ? AppColors.navy900 : AppColors.inkMuted,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  destination.label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: AppColors.navy900,
                  ),
                ),
              ),
              if (badge) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.orange,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
