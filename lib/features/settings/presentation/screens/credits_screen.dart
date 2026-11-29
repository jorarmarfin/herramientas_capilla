import 'package:animate_do/animate_do.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_constants.dart';

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Créditos')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FadeInDown(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: scheme.secondary.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.favorite_rounded,
                        color: scheme.secondary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Text(
                        'Gracias por usar ${AppConstants.appName} y apoyar '
                        'el servicio en tu capilla.',
                        style: TextStyle(height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          FadeInDown(
            delay: const Duration(milliseconds: 80),
            child: const _SectionLabel('Desarrollador'),
          ),
          FadeInDown(
            delay: const Duration(milliseconds: 100),
            child: const _CreditTile(
              icon: Icons.code_rounded,
              title: 'Ing. Software',
              subtitle: 'Luis Fernando Mayta Campos',
            ),
          ),
          FadeInDown(
            delay: const Duration(milliseconds: 120),
            child: _CreditTile(
              icon: Icons.language_rounded,
              title: 'Sitio Web',
              subtitle: 'luisitomayta.com',
              onTap: () => _launchUrl('https://luisitomayta.com'),
              isLink: true,
            ),
          ),
          FadeInDown(
            delay: const Duration(milliseconds: 160),
            child: const _SectionLabel('Tecnología'),
          ),
          FadeInDown(
            delay: const Duration(milliseconds: 180),
            child: const _CreditTile(
              icon: Icons.flutter_dash_rounded,
              title: 'Framework',
              subtitle: 'Flutter',
            ),
          ),
          FadeInDown(
            delay: const Duration(milliseconds: 200),
            child: const _CreditTile(
              icon: Icons.data_object_rounded,
              title: 'Lenguaje',
              subtitle: 'Dart',
            ),
          ),
          FadeInDown(
            delay: const Duration(milliseconds: 220),
            child: const _CreditTile(
              icon: Icons.design_services_rounded,
              title: 'Diseño',
              subtitle: 'Material 3 y arquitectura modular por features',
            ),
          ),
          const SizedBox(height: 24),
          FadeInUp(
            delay: const Duration(milliseconds: 260),
            child: OutlinedButton.icon(
              onPressed: _shareApp,
              icon: const Icon(Icons.share_rounded),
              label: const Text('Compartir ${AppConstants.appName}'),
            ),
          ),
          const SizedBox(height: 32),
          FadeInUp(
            delay: const Duration(milliseconds: 300),
            child: Text(
              'Hecho con amor para servir a la comunidad.',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.secondary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          FadeInUp(
            delay: const Duration(milliseconds: 320),
            child: Center(
              child: Chip(label: const Text('v${AppConstants.appVersion}')),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  void _shareApp() {
    SharePlus.instance.share(
      ShareParams(
        text:
            'Descarga ${AppConstants.appName} — pequeñas herramientas para '
            'organizar las actividades de tu capilla.\n'
            'https://play.google.com/store/apps/details?id=${AppConstants.applicationId}',
        subject: AppConstants.appName,
      ),
    );
  }

  Future<void> _launchUrl(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 6, left: 4),
      child: Text(
        label.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _CreditTile extends StatelessWidget {
  const _CreditTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.isLink = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool isLink;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          leading: Icon(icon, color: scheme.secondary, size: 22),
          title: Text(title),
          subtitle: Text(
            subtitle,
            style: TextStyle(
              color: isLink ? scheme.primary : scheme.onSurfaceVariant,
              decoration: isLink ? TextDecoration.underline : null,
            ),
          ),
          trailing: onTap != null
              ? const Icon(Icons.open_in_new_rounded, size: 18)
              : null,
          onTap: onTap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}
