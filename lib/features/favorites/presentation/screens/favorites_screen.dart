import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/tool_registry.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../home/presentation/providers/favorites_provider.dart';
import '../../../home/presentation/widgets/tool_grid.dart';

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Favoritos')),
      body: favorites.when(
        loading: () => const Center(child: AppLoader()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudieron cargar los favoritos',
        ),
        data: (ids) {
          final tools = toolRegistry.where((t) => ids.contains(t.id)).toList();
          if (tools.isEmpty) {
            return EmptyState(
              icon: Icons.star_border_rounded,
              title: 'Aún no tienes favoritos',
              message: 'Toca la estrella de una herramienta para tenerla a mano aquí.',
              action: OutlinedButton(
                onPressed: () => context.go('/inicio'),
                child: const Text('Ver herramientas'),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [ToolGrid(tools: tools)],
          );
        },
      ),
    );
  }
}
