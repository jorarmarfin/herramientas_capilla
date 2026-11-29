import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_colors.dart';
import '../features/home/presentation/providers/search_request_provider.dart';

/// Ramas del StatefulShellRoute (ver router.dart).
abstract final class ShellBranch {
  static const home = 0;
  static const favorites = 1;
  static const history = 2;
  static const settings = 3;
}

/// Contenedor con barra inferior con muesca: Inicio en el botón central;
/// Favoritos y Buscar a la izquierda; Historial y Ajustes a la derecha.
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _go(int branch) => navigationShell.goBranch(
    branch,
    initialLocation: branch == navigationShell.currentIndex,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = navigationShell.currentIndex;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      body: navigationShell,
      extendBody: false,
      floatingActionButton: keyboardOpen
          ? null
          : HomeFab(
              selected: current == ShellBranch.home,
              onPressed: () => _go(ShellBranch.home),
            ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: AppBottomNav(
        items: [
          AppNavItem(
            icon: Icons.star_border_rounded,
            selectedIcon: Icons.star_rounded,
            label: 'Favoritos',
            selected: current == ShellBranch.favorites,
            onTap: () => _go(ShellBranch.favorites),
          ),
          AppNavItem(
            icon: Icons.search_rounded,
            label: 'Buscar',
            selected: false,
            onTap: () {
              _go(ShellBranch.home);
              // Tras cambiar de rama, enfocar el buscador del Inicio.
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => ref.read(searchRequestProvider.notifier).request(),
              );
            },
          ),
          AppNavItem(
            icon: Icons.history_rounded,
            label: 'Historial',
            selected: current == ShellBranch.history,
            onTap: () => _go(ShellBranch.history),
          ),
          AppNavItem(
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings_rounded,
            label: 'Ajustes',
            selected: current == ShellBranch.settings,
            onTap: () => _go(ShellBranch.settings),
          ),
        ],
      ),
    );
  }
}

/// Botón central «Inicio» encajado en la muesca: degradado azul y aro dorado.
class HomeFab extends StatelessWidget {
  const HomeFab({super.key, required this.selected, required this.onPressed});

  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Inicio',
      excludeSemantics: true,
      child: SizedBox(
        width: 64,
        height: 64,
        child: FloatingActionButton(
          heroTag: 'home-fab',
          tooltip: 'Inicio',
          onPressed: onPressed,
          elevation: 4,
          shape: CircleBorder(
            side: BorderSide(color: AppColors.gold, width: selected ? 3 : 1.5),
          ),
          backgroundColor: AppColors.brand,
          child: Ink(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1E5482), AppColors.brand],
              ),
            ),
            child: const SizedBox.expand(
              child: Icon(Icons.home_rounded, color: Colors.white, size: 30),
            ),
          ),
        ),
      ),
    );
  }
}

class AppNavItem {
  const AppNavItem({
    required this.icon,
    this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
}

/// Barra blanca con muesca circular para el botón central; 2 opciones a
/// cada lado. El estado activo se marca con color, peso y subrayado dorado
/// (no solo con color).
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.items})
    : assert(items.length == 4);

  final List<AppNavItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return BottomAppBar(
      color: dark ? theme.colorScheme.surfaceContainer : Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shadowColor: const Color(0x330D3B66),
      shape: const CircularNotchedRectangle(),
      notchMargin: 8,
      padding: EdgeInsets.zero,
      height: 68,
      child: Row(
        children: [
          Expanded(child: _NavButton(item: items[0])),
          Expanded(child: _NavButton(item: items[1])),
          const SizedBox(width: 76), // hueco para el botón central
          Expanded(child: _NavButton(item: items[2])),
          Expanded(child: _NavButton(item: items[3])),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item});
  final AppNavItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = item.selected;
    final color = selected
        ? (theme.brightness == Brightness.dark
              ? theme.colorScheme.primary
              : AppColors.brand)
        : theme.colorScheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? (item.selectedIcon ?? item.icon) : item.icon,
                color: color,
                size: 24,
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.label,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: selected ? 20 : 0,
                height: 3,
                decoration: BoxDecoration(
                  color: AppColors.gold,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
