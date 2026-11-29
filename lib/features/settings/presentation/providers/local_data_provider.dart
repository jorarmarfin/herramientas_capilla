import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/storage_providers.dart';
import '../../../home/presentation/providers/favorites_provider.dart';

/// Borra todos los datos locales (SQLite + preferencias) y reabre la base
/// vacía. Debe llamarse solo tras confirmación del usuario.
Future<void> clearLocalData(WidgetRef ref) async {
  final db = await ref.read(appDatabaseProvider.future);
  await db.deleteAll();
  await ref.read(preferencesStoreProvider).clear();
  ref.invalidate(appDatabaseProvider);
  ref.invalidate(favoritesProvider);
}
