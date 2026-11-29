import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../data/chapel_groups_repository.dart';
import '../../domain/chapel_group.dart';
import '../screens/chapel_groups_screen.dart';

/// Selector de «Mis grupos» reutilizable en cualquier herramienta (sorteo,
/// turnos, sobres, aportes…). Devuelve los grupos elegidos en su orden, o
/// `null` si se cancela. Los grupos cuyo nombre ya está en [alreadyUsed]
/// aparecen deshabilitados.
Future<List<ChapelGroup>?> pickChapelGroups(
  BuildContext context, {
  String title = 'Elegir de mis grupos',
  Iterable<String> alreadyUsed = const [],
  bool selectAllByDefault = true,
}) {
  return showModalBottomSheet<List<ChapelGroup>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _GroupPickerSheet(
      title: title,
      alreadyUsed: alreadyUsed.map(foldForSearch).toSet(),
      selectAllByDefault: selectAllByDefault,
    ),
  );
}

class _GroupPickerSheet extends ConsumerStatefulWidget {
  const _GroupPickerSheet({
    required this.title,
    required this.alreadyUsed,
    required this.selectAllByDefault,
  });

  final String title;
  final Set<String> alreadyUsed;
  final bool selectAllByDefault;

  @override
  ConsumerState<_GroupPickerSheet> createState() => _GroupPickerSheetState();
}

class _GroupPickerSheetState extends ConsumerState<_GroupPickerSheet> {
  Set<String>? _selected;

  bool _used(ChapelGroup g) =>
      widget.alreadyUsed.contains(foldForSearch(g.name));

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(chapelGroupsProvider);
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scroll) => async.when(
        loading: () => const Center(child: AppLoader()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudieron cargar los grupos',
        ),
        data: (groups) {
          if (groups.isEmpty) {
            return EmptyState(
              icon: Icons.diversity_3_outlined,
              title: 'Aún no tienes grupos',
              message:
                  'Crea los grupos de tu capilla una sola vez y úsalos '
                  'en todas las herramientas.',
              action: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  context.push(kChapelGroupsRoute);
                },
                icon: const Icon(Icons.group_add_outlined),
                label: const Text('Crear mis grupos'),
              ),
            );
          }
          final available = groups.where((g) => !_used(g)).toList();
          final selected = _selected ??= widget.selectAllByDefault
              ? available.map((g) => g.id).toSet()
              : <String>{};
          final allOn =
              available.isNotEmpty &&
              available.every((g) => selected.contains(g.id));
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    TextButton(
                      onPressed: available.isEmpty
                          ? null
                          : () => setState(() {
                              if (allOn) {
                                selected.clear();
                              } else {
                                selected.addAll(available.map((g) => g.id));
                              }
                            }),
                      child: Text(allOn ? 'Ninguno' : 'Todos'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scroll,
                  children: [
                    for (final g in groups)
                      CheckboxListTile(
                        value: _used(g) || selected.contains(g.id),
                        onChanged: _used(g)
                            ? null
                            : (v) => setState(
                                () => v == true
                                    ? selected.add(g.id)
                                    : selected.remove(g.id),
                              ),
                        title: Text(g.name),
                        subtitle: _used(g)
                            ? const Text('Ya está en la lista')
                            : (g.description == null
                                  ? null
                                  : Text(g.description!)),
                      ),
                    ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: const Text('Administrar mis grupos'),
                      onTap: () {
                        Navigator.pop(context);
                        context.push(kChapelGroupsRoute);
                      },
                    ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: selected.isEmpty
                          ? null
                          : () => Navigator.pop(
                              context,
                              groups
                                  .where((g) => selected.contains(g.id))
                                  .toList(),
                            ),
                      icon: const Icon(Icons.check_rounded),
                      label: Text('Usar ${selected.length} grupos'),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
