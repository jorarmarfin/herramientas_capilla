import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../providers/local_data_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          const _SectionLabel('Mi capilla'),
          ListTile(
            leading: const Icon(Icons.diversity_3_outlined),
            title: const Text('Mis grupos'),
            subtitle: const Text(
              'Grupos de la capilla para sorteos, comisiones, turnos y más',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/herramientas/grupos'),
          ),
          const Divider(),
          const _SectionLabel('Privacidad'),
          const ListTile(
            leading: Icon(Icons.phone_android_rounded),
            title: Text('Datos solo en este dispositivo'),
            subtitle: Text(
              'La app funciona sin Internet y no envía información fuera '
              'del teléfono.',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.policy_outlined),
            title: const Text('Política de privacidad'),
            subtitle: const Text('Se abre en el navegador'),
            trailing: const Icon(Icons.open_in_new_rounded),
            onTap: () => launchUrl(
              Uri.parse(AppConstants.privacyPolicyUrl),
              mode: LaunchMode.externalApplication,
            ),
          ),
          ListTile(
            leading: Icon(Icons.delete_forever_outlined, color: scheme.error),
            title: Text(
              'Borrar datos locales',
              style: TextStyle(color: scheme.error),
            ),
            subtitle: const Text(
              'Elimina sorteos, registros, listas, favoritos y preferencias.',
            ),
            onTap: () => _confirmClear(context, ref),
          ),
          const Divider(),
          const _SectionLabel('Acerca de'),
          ListTile(
            leading: const Icon(Icons.favorite_outline_rounded),
            title: const Text('Créditos'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/creditos'),
          ),
          const ListTile(
            leading: Icon(Icons.info_outline_rounded),
            title: Text('Versión'),
            subtitle: Text(AppConstants.appVersion),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final ok = await confirmDestructive(
      context,
      title: '¿Borrar datos locales?',
      message:
          'Se eliminarán todos los datos guardados en este dispositivo. '
          'Esta acción no se puede deshacer.',
      confirmLabel: 'Borrar todo',
    );
    if (!ok || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await clearLocalData(ref);
      messenger.showSnackBar(
        const SnackBar(content: Text('Datos locales eliminados')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudieron borrar los datos')),
      );
    }
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Semantics(
        header: true,
        child: Text(
          label.toUpperCase(),
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            letterSpacing: 1.2,
          ),
        ),
      ),
    );
  }
}
