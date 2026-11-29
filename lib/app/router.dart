import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/tool_placeholder_screen.dart';
import '../features/favorites/presentation/screens/favorites_screen.dart';
import '../features/history/presentation/screens/history_screen.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/settings/presentation/screens/credits_screen.dart';
import '../features/settings/presentation/screens/settings_screen.dart';
import 'main_shell.dart';
import 'tool_registry.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter buildRouter({String initialLocation = '/inicio'}) => GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: initialLocation,
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => MainShell(navigationShell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/inicio',
              builder: (context, state) => const HomeScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/favoritos',
              builder: (context, state) => const FavoritesScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/historial',
              builder: (context, state) => const HistoryScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/ajustes',
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
    // Cada herramienta abre a pantalla completa, sobre la barra inferior,
    // con botón de regreso.
    for (final tool in toolRegistry)
      GoRoute(
        path: tool.route,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            tool.builder?.call(context) ?? ToolPlaceholderScreen(tool: tool),
        routes: tool.subRoutes,
      ),
    GoRoute(
      path: '/creditos',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (context, state) => const CreditsScreen(),
    ),
  ],
);
