import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/core/providers/storage_providers.dart';
import 'package:herramientas_capilla/core/storage/preferences_store.dart';
import 'package:herramientas_capilla/features/home/presentation/providers/favorites_provider.dart';

void main() {
  ProviderContainer containerWith(PreferencesStore prefs) {
    final c = ProviderContainer(
      overrides: [preferencesStoreProvider.overrideWithValue(prefs)],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('alterna favoritos y persiste entre instancias', () async {
    final prefs = InMemoryPreferencesStore();
    var c = containerWith(prefs);
    expect(await c.read(favoritesProvider.future), isEmpty);

    await c.read(favoritesProvider.notifier).toggle('raffle');
    await c.read(favoritesProvider.notifier).toggle('checklist');
    expect(c.read(favoritesProvider).value, {'raffle', 'checklist'});

    await c.read(favoritesProvider.notifier).toggle('raffle');
    expect(c.read(favoritesProvider).value, {'checklist'});

    // Simula reabrir la app.
    c = containerWith(prefs);
    expect(await c.read(favoritesProvider.future), {'checklist'});
  });

  test('ignora ids que ya no existen en el registro', () async {
    final prefs = InMemoryPreferencesStore();
    await prefs.setStringList(FavoritesNotifier.prefsKey, [
      'raffle',
      'herramienta_eliminada',
    ]);
    final c = containerWith(prefs);
    expect(await c.read(favoritesProvider.future), {'raffle'});
  });
}
