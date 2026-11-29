import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;

import '../core/constants/app_constants.dart';
import '../core/providers/storage_providers.dart';
import '../core/storage/app_database.dart';
import '../core/theme/app_theme.dart';
import '../core/services/app_update_service.dart';
import '../core/widgets/brand_splash.dart';
import '../core/widgets/confirm_dialog.dart';
import '../features/settings/presentation/providers/local_data_provider.dart';
import 'router.dart';

class HerramientasCapillaApp extends ConsumerStatefulWidget {
  const HerramientasCapillaApp({super.key, this.initialLocation = '/inicio'});

  final String initialLocation;

  @override
  ConsumerState<HerramientasCapillaApp> createState() => _AppState();
}

class _AppState extends ConsumerState<HerramientasCapillaApp> {
  late final GoRouter _router = buildRouter(
    initialLocation: widget.initialLocation,
  );
  final _updates = AppUpdateService();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Buscar actualización en Play Store al abrir y al volver a la app.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _updates.check(force: true),
    );
    _lifecycle = AppLifecycleListener(onResume: _updates.check);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bootstrap = ref.watch(bootstrapProvider);
    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      locale: const Locale('es', 'PE'),
      supportedLocales: const [Locale('es', 'PE'), Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: _router,
      builder: (context, child) => switch (bootstrap) {
        AsyncData() => child ?? const SizedBox.shrink(),
        AsyncError(:final error) => Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => _BootstrapError(error: error),
          ),
        ),
        _ => const BrandSplash(),
      },
    );
  }
}

/// Recuperación controlada si la base local no abre (SPEC §9, G03).
/// Nunca borra datos sin confirmación explícita.
class _BootstrapError extends ConsumerWidget {
  const _BootstrapError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 56,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(height: 16),
                Text(
                  'No se pudieron abrir los datos locales',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Puedes reintentar. Si el problema continúa, restablece los '
                  'datos locales (se perderá lo guardado en este dispositivo).',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => ref.invalidate(appDatabaseProvider),
                  child: const Text('Reintentar'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => _reset(context, ref),
                  child: const Text('Restablecer datos locales'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _reset(BuildContext context, WidgetRef ref) async {
    final ok = await confirmDestructive(
      context,
      title: '¿Restablecer datos locales?',
      message: 'Se eliminará todo lo guardado en este dispositivo.',
      confirmLabel: 'Restablecer',
    );
    if (!ok) return;
    try {
      await clearLocalData(ref);
    } catch (_) {
      // Si la base ni siquiera abrió, borramos el archivo directamente.
      final factory = ref.read(databaseFactoryProvider);
      final path = await resolveDatabasePath(ref.read(databasePathProvider));
      await factory.deleteDatabase(
        path ?? p.join(await factory.getDatabasesPath(), AppDatabase.fileName),
      );
      await ref.read(preferencesStoreProvider).clear();
      ref.invalidate(appDatabaseProvider);
    }
  }
}
