import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/tool_registry.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/entrance.dart';
import '../providers/search_request_provider.dart';
import '../widgets/home_header.dart';
import '../widgets/tool_grid.dart';

/// Catálogo de herramientas agrupado por categoría, con búsqueda por nombre.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  static List<ToolDescriptor> filterTools(String query) {
    final q = foldForSearch(query);
    if (q.isEmpty) return toolRegistry;
    return toolRegistry
        .where(
          (t) =>
              foldForSearch(t.title).contains(q) ||
              foldForSearch(t.description).contains(q),
        )
        .toList();
  }

  void _focusSearch() {
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
    _searchFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(searchRequestProvider, (_, _) => _focusSearch());
    final tools = filterTools(_query);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: ListView(
          controller: _scroll,
          padding: EdgeInsets.zero,
          children: [
            const Entrance(kind: EntranceKind.fadeIn, child: HomeHeader()),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SearchField(
                    controller: _searchController,
                    focusNode: _searchFocus,
                    onChanged: (v) => setState(() => _query = v),
                    onClear: () {
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                  ),
                  if (tools.isEmpty)
                    EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'Sin resultados',
                      message:
                          'Ninguna herramienta coincide con «${_query.trim()}».',
                    )
                  else
                    for (final category in ToolCategory.values)
                      ..._section(
                        category,
                        tools.where((t) => t.category == category).toList(),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _section(ToolCategory category, List<ToolDescriptor> tools) {
    if (tools.isEmpty) return const [];
    return [
      Entrance(
        kind: EntranceKind.slideLeft,
        child: CategoryHeader(category: category),
      ),
      ToolGrid(tools: tools),
    ];
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(30),
      borderSide: BorderSide(color: theme.colorScheme.outlineVariant),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0D3B66).withValues(alpha: dark ? 0 : 0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ValueListenableBuilder(
        valueListenable: controller,
        builder: (context, value, _) => TextField(
          controller: controller,
          focusNode: focusNode,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Buscar herramienta…',
            filled: true,
            fillColor: dark
                ? theme.colorScheme.surfaceContainerHigh
                : Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
            prefixIcon: const Padding(
              padding: EdgeInsets.only(left: 12, right: 4),
              child: Icon(Icons.search_rounded, size: 26),
            ),
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Limpiar búsqueda',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: onClear,
                  ),
            border: border,
            enabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: BorderSide(
                color: theme.colorScheme.secondary,
                width: 1.5,
              ),
            ),
          ),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

/// Título de categoría: icono dorado, nombre y línea dorada degradada.
class CategoryHeader extends StatelessWidget {
  const CategoryHeader({super.key, required this.category});
  final ToolCategory category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gold = theme.colorScheme.secondary;
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Row(
        children: [
          Icon(category.icon, color: gold, size: 28),
          const SizedBox(width: 12),
          Flexible(
            flex: 5,
            child: Semantics(
              header: true,
              child: Text(
                category.label,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 2,
            child: Container(
              height: 1.2,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [gold, gold.withValues(alpha: 0.15)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
