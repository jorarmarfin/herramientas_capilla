import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/tool_registry.dart';
import '../../../../core/providers/storage_providers.dart';

/// Ids de herramientas favoritas, guardados en preferencias locales.
class FavoritesNotifier extends AsyncNotifier<Set<String>> {
  static const prefsKey = 'favorite_tool_ids';

  @override
  Future<Set<String>> build() async {
    final stored =
        await ref.watch(preferencesStoreProvider).getStringList(prefsKey) ??
        const [];
    // Ignora ids de herramientas que ya no existen en el registro.
    return stored.where((id) => toolById(id) != null).toSet();
  }

  Future<void> toggle(String toolId) async {
    final current = state.value ?? await future;
    final next = {...current};
    if (!next.remove(toolId)) next.add(toolId);
    // Persistir antes de publicar el nuevo estado.
    await ref
        .read(preferencesStoreProvider)
        .setStringList(prefsKey, next.toList());
    state = AsyncData(next);
  }
}

final favoritesProvider = AsyncNotifierProvider<FavoritesNotifier, Set<String>>(
  FavoritesNotifier.new,
);
