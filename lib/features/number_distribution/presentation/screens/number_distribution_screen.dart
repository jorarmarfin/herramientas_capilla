import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/clock_provider.dart';
import '../../../../core/storage/json_document_store.dart';
import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/share.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/corrupt_data_view.dart';
import '../../../../core/widgets/entrance.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/text_prompt.dart';
import '../../../chapel_groups/presentation/widgets/group_picker.dart';
import '../../data/distribution_repository.dart';
import '../../domain/envelope_distribution.dart';

class NumberDistributionScreen extends ConsumerStatefulWidget {
  const NumberDistributionScreen({super.key});

  @override
  ConsumerState<NumberDistributionScreen> createState() =>
      _NumberDistributionScreenState();
}

class _NumberDistributionScreenState
    extends ConsumerState<NumberDistributionScreen> {
  final _start = TextEditingController();
  final _end = TextEditingController();
  final _count = TextEditingController();
  final _search = TextEditingController();
  final _item = TextEditingController();
  DistributionMode _mode = DistributionMode.numbered;

  DistributionRepository? _repo;
  DistributionDraft? _doc;
  bool _loaded = false;
  bool _corrupt = false;

  /// Id del documento dañado que se muestra (para poder borrarlo).
  String? _corruptId;
  List<String> _names = [];
  List<EnvelopeAllocation>? _result;
  DistributionErrors _errors = const DistributionErrors();
  bool _showErrors = false;
  Timer? _saveDebounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Abre la distribución [id] o, sin id, la última usada. Si no hay
  /// ninguna, crea la primera.
  Future<void> _load({String? id}) async {
    final DistributionRepository repo =
        _repo ?? await ref.read(distributionRepositoryProvider.future);
    _repo = repo;
    final DocumentLoad<DistributionDraft> load;
    if (id != null) {
      load = await repo.load(id);
    } else {
      final all = await repo.list();
      load = all.isEmpty ? const DocumentMissing() : all.first;
    }
    if (!mounted) return;
    switch (load) {
      case DocumentCorrupt(id: final badId):
        setState(() {
          _doc = null;
          _corrupt = true;
          _corruptId = badId;
          _loaded = true;
        });
      case DocumentLoaded(:final value):
        _apply(value);
      case DocumentMissing():
        if (id != null) return _load();
        final first = DistributionDraft.create(
          title: kDefaultDistributionTitle,
          now: ref.read(clockProvider)(),
        );
        _apply(first);
        await repo.save(first);
    }
  }

  void _apply(DistributionDraft draft) {
    setState(() {
      _doc = draft;
      _corruptId = null;
      _item.text = draft.item;
      _mode = draft.mode;
      _start.text = draft.start;
      _end.text = draft.end;
      _names = [...draft.names];
      _count.text = '${_names.length}';
      _search.clear();
      _errors = _validate();
      _result = null;
      _showErrors = false;
      if (draft.calculated && _errors.isValid) _result = _compute();
      _loaded = true;
      _corrupt = false;
    });
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    // Guardar al salir; un fallo aquí no debe romper el cierre de pantalla.
    if (_doc != null && !_corrupt) _repo?.save(_draft()).catchError((_) {});
    for (final c in [_start, _end, _count, _search, _item]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _numbered => _mode == DistributionMode.numbered;

  /// Lo que se reparte (plural), p. ej. «sobres», «panes».
  String get _itemName => distributionItemOrDefault(_item.text);

  DistributionDraft _draft() => _doc!.copyWith(
    item: _item.text,
    mode: _mode,
    start: _start.text,
    end: _end.text,
    names: _names,
    calculated: _result != null,
  );

  void _scheduleSave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 400), _saveNow);
  }

  /// Guarda ya la distribución abierta (antes de cambiar a otra).
  Future<void> _saveNow() async {
    _saveDebounce?.cancel();
    if (_doc == null || _corrupt) return;
    try {
      await _repo?.save(_draft());
    } catch (_) {
      if (mounted) showMessage(context, 'No se pudo guardar');
    }
  }

  /// En modo cantidad se reparte la serie 1..total.
  int? get _startValue => _numbered ? int.tryParse(_start.text.trim()) : 1;

  DistributionErrors _validate() => validateDistribution(
    start: _startValue,
    end: int.tryParse(_end.text.trim()),
    groupCount: int.tryParse(_count.text.trim()),
    names: _names,
    item: _itemName,
  );

  List<EnvelopeAllocation> _compute() =>
      distributeEnvelopes(_startValue!, int.parse(_end.text.trim()), [
        for (var i = 0; i < _names.length; i++)
          Group(id: 'g${i + 1}', name: _names[i]),
      ]);

  /// Cualquier edición invalida el resultado anterior (SPEC §6, D06).
  void _onInputChanged() {
    setState(() {
      _result = null;
      _search.clear();
      _errors = _validate();
    });
    _scheduleSave();
  }

  void _onCountChanged(String text) {
    final n = int.tryParse(text.trim());
    if (n != null && n >= 1 && n <= kMaxGroups) {
      if (n > _names.length) {
        final existing = _names.map((e) => e.trim().toLowerCase()).toSet();
        var next = _names.length + 1;
        while (_names.length < n) {
          var candidate = 'Grupo $next';
          while (existing.contains(candidate.toLowerCase())) {
            candidate = 'Grupo ${++next}';
          }
          _names.add(candidate);
          existing.add(candidate.toLowerCase());
          next++;
        }
      } else if (n < _names.length) {
        _names = _names.sublist(0, n);
      }
    }
    _onInputChanged();
  }

  void _distribute() {
    final errors = _validate();
    setState(() {
      _errors = errors;
      _showErrors = true;
      _result = errors.isValid ? _compute() : null;
    });
    _scheduleSave();
    if (errors.isValid) FocusScope.of(context).unfocus();
  }

  Future<void> _editName(int index) async {
    final controller = TextEditingController(text: _names[index]);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Nombre del grupo ${index + 1}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (name == null) return;
    _names[index] = name.trim();
    _onInputChanged();
  }

  Future<void> _importNames() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pegar nombres'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 5,
          maxLines: 10,
          decoration: const InputDecoration(hintText: 'Un nombre por línea'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Importar'),
          ),
        ],
      ),
    );
    if (text == null) return;
    final names = parseNameLines(text);
    if (names.isEmpty) return;
    if (names.length > kMaxGroups) {
      if (mounted) showMessage(context, 'Máximo $kMaxGroups grupos');
      return;
    }
    _names = names;
    _count.text = '${names.length}';
    _showErrors = true;
    _onInputChanged();
  }

  /// Usa «Mis grupos» como grupos de la distribución (en su orden).
  Future<void> _useChapelGroups() async {
    final groups = await pickChapelGroups(
      context,
      title: '¿Entre qué grupos repartir?',
    );
    if (groups == null || groups.isEmpty) return;
    _names = groups.map((g) => g.name).toList();
    _count.text = '${_names.length}';
    _showErrors = true;
    _onInputChanged();
  }

  Future<String?> _askTitle({
    required String title,
    String initial = '',
    String confirm = 'Guardar',
  }) async {
    final name = await askText(
      context,
      title: title,
      label: 'Nombre de la distribución',
      hint: 'Ej. Sobres colecta de Navidad',
      initial: initial,
      confirm: confirm,
    );
    if (name == null || !mounted) return null;
    final error = validateDistributionTitle(name);
    if (error != null) {
      showMessage(context, error);
      return null;
    }
    return name.trim();
  }

  /// Crea otra distribución; la actual queda guardada en «Mis
  /// distribuciones».
  Future<void> _newDistribution() async {
    final title = await _askTitle(
      title: 'Nueva distribución',
      confirm: 'Crear',
    );
    if (title == null) return;
    await _saveNow();
    final doc = DistributionDraft.create(
      title: title,
      now: ref.read(clockProvider)(),
    );
    _apply(doc);
    try {
      await _repo?.save(doc);
    } catch (_) {
      if (mounted) showMessage(context, 'No se pudo guardar');
    }
  }

  Future<void> _rename() async {
    final doc = _doc;
    if (doc == null) return;
    final title = await _askTitle(title: 'Cambiar nombre', initial: doc.title);
    if (title == null) return;
    setState(() => _doc = doc.copyWith(title: title));
    await _saveNow();
  }

  Future<void> _resetValues() async {
    final ok = await confirmDestructive(
      context,
      title: '¿Restablecer valores?',
      message:
          'La serie y los grupos de «${_doc?.title}» vuelven a los valores '
          'iniciales. El nombre se conserva.',
      confirmLabel: 'Restablecer',
    );
    if (!ok || _doc == null) return;
    _apply(_doc!.resetValues());
    await _saveNow();
  }

  Future<void> _deleteCurrent() async {
    final doc = _doc;
    if (doc == null) return;
    final ok = await confirmDestructive(
      context,
      title: '¿Borrar «${doc.title}»?',
      message: 'Se borrará del teléfono. No se puede deshacer.',
      confirmLabel: 'Borrar',
    );
    if (!ok) return;
    _saveDebounce?.cancel();
    _doc = null;
    await _repo?.delete(doc.id);
    if (mounted) showMessage(context, 'Distribución borrada');
    await _load();
  }

  Future<void> _openList() async {
    await _saveNow();
    if (!mounted || _repo == null) return;
    final currentId = _doc?.id;
    final choice = await showModalBottomSheet<_SheetChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _DistributionsSheet(repo: _repo!, currentId: currentId),
    );
    if (!mounted) return;
    switch (choice) {
      case _OpenDistribution(:final id):
        if (id != _doc?.id) await _load(id: id);
      case _CreateDistribution():
        await _newDistribution();
      case null:
        // Pudo borrarse la abierta desde la lista.
        final still = currentId == null ? null : await _repo!.load(currentId);
        if (still is DocumentMissing) {
          _doc = null;
          await _load();
        }
    }
  }

  String _summary(List<EnvelopeAllocation> result) =>
      allocationsSummary(result, item: _itemName, mode: _mode);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_doc?.title ?? 'Distribución'),
        actions: [
          IconButton(
            tooltip: 'Mis distribuciones',
            icon: const Icon(Icons.folder_copy_outlined),
            onPressed: _loaded ? _openList : null,
          ),
          if (_loaded && !_corrupt && _result != null)
            IconButton(
              tooltip: 'Compartir por WhatsApp',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => shareViaWhatsApp(
                _summary(_result!),
                subject: 'Distribución de $_itemName',
              ),
            ),
          PopupMenuButton<String>(
            enabled: _loaded,
            onSelected: (v) => switch (v) {
              'new' => _newDistribution(),
              'rename' => _rename(),
              'reset' => _resetValues(),
              'delete' => _deleteCurrent(),
              _ => null,
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'new',
                child: Text('Nueva distribución'),
              ),
              if (_doc != null) ...const [
                PopupMenuItem(value: 'rename', child: Text('Cambiar nombre')),
                PopupMenuItem(
                  value: 'reset',
                  child: Text('Restablecer valores'),
                ),
                PopupMenuItem(value: 'delete', child: Text('Borrar')),
              ],
            ],
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: AppLoader())
          : _corrupt
          ? CorruptDataView(
              what: 'la distribución guardada',
              onReset: () async {
                if (_corruptId != null) await _repo?.delete(_corruptId!);
                await _load();
              },
            )
          : _buildForm(context),
    );
  }

  Widget _buildForm(BuildContext context) {
    final errors = _showErrors ? _errors : const DistributionErrors();
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        TextField(
          controller: _item,
          textCapitalization: TextCapitalization.none,
          decoration: const InputDecoration(
            labelText: '¿Qué se reparte?',
            hintText: 'Ej. sobres, rifas, panes, cancioneros',
            helperText: 'Escríbelo en plural',
            prefixIcon: Icon(Icons.inventory_2_outlined),
          ),
          // Cambiar el nombre no altera el cálculo: no invalida el resultado.
          onChanged: (_) {
            setState(() => _errors = _validate());
            _scheduleSave();
          },
        ),
        const SizedBox(height: 12),
        SegmentedButton<DistributionMode>(
          segments: const [
            ButtonSegment(
              value: DistributionMode.numbered,
              icon: Icon(Icons.format_list_numbered_rounded),
              label: Text('Con numeración'),
            ),
            ButtonSegment(
              value: DistributionMode.quantity,
              icon: Icon(Icons.pin_outlined),
              label: Text('Solo cantidad'),
            ),
          ],
          selected: {_mode},
          onSelectionChanged: (v) {
            _mode = v.first;
            _onInputChanged();
          },
        ),
        const SizedBox(height: 6),
        Text(
          _numbered
              ? 'Cada grupo recibe un rango de números (ej. del 1 al 200).'
              : 'Solo se calcula cuántos $_itemName le tocan a cada grupo.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        if (!_numbered)
          TextField(
            controller: _end,
            keyboardType: TextInputType.number,
            inputFormatters: digits,
            decoration: InputDecoration(
              labelText: 'Cantidad total de $_itemName',
              errorText: errors.end,
              errorMaxLines: 3,
            ),
            onChanged: (_) => _onInputChanged(),
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _start,
                  keyboardType: TextInputType.number,
                  inputFormatters: digits,
                  decoration: InputDecoration(
                    labelText: 'Número inicial',
                    errorText: errors.start,
                    errorMaxLines: 3,
                  ),
                  onChanged: (_) => _onInputChanged(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _end,
                  keyboardType: TextInputType.number,
                  inputFormatters: digits,
                  decoration: InputDecoration(
                    labelText: 'Número final',
                    errorText: errors.end,
                    errorMaxLines: 3,
                  ),
                  onChanged: (_) => _onInputChanged(),
                ),
              ),
            ],
          ),
        const SizedBox(height: 12),
        TextField(
          controller: _count,
          keyboardType: TextInputType.number,
          inputFormatters: digits,
          decoration: InputDecoration(
            labelText: 'Cantidad de grupos',
            errorText: errors.groupCount,
            errorMaxLines: 3,
          ),
          onChanged: _onCountChanged,
        ),
        SectionHeader(
          'Grupos (${_names.length})',
          trailing: Wrap(
            children: [
              TextButton.icon(
                onPressed: _useChapelGroups,
                icon: const Icon(Icons.diversity_3_outlined),
                label: const Text('Mis grupos'),
              ),
              TextButton.icon(
                onPressed: _importNames,
                icon: const Icon(Icons.content_paste_rounded),
                label: const Text('Pegar lista'),
              ),
            ],
          ),
        ),
        Card(
          child: ExpansionTile(
            shape: const Border(),
            initiallyExpanded: _names.length <= 10 || errors.names.isNotEmpty,
            title: Text(
              _names.take(3).join(', ') + (_names.length > 3 ? '…' : ''),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: errors.names.isEmpty
                ? const Text('Toca un grupo para cambiar su nombre')
                : Text(
                    '${errors.names.length} nombre(s) con problemas',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
            children: [
              SizedBox(
                height: (_names.length.clamp(1, 8)) * 56.0,
                child: ListView.builder(
                  itemCount: _names.length,
                  itemBuilder: (context, i) => ListTile(
                    dense: true,
                    leading: CircleAvatar(radius: 14, child: Text('${i + 1}')),
                    title: Text(_names[i].isEmpty ? '(sin nombre)' : _names[i]),
                    subtitle: errors.names[i] == null
                        ? null
                        : Text(
                            errors.names[i]!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                    trailing: const Icon(Icons.edit_outlined, size: 20),
                    onTap: () => _editName(i),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _distribute,
          icon: const Icon(Icons.call_split_rounded),
          label: Text('Distribuir $_itemName'),
        ),
        if (_result != null) ..._buildResult(context, _result!),
      ],
    );
  }

  List<Widget> _buildResult(
    BuildContext context,
    List<EnvelopeAllocation> result,
  ) {
    final theme = Theme.of(context);
    final total = result.fold<int>(0, (s, a) => s + a.count);
    final item = _itemName;
    final query = _numbered ? int.tryParse(_search.text.trim()) : null;
    final found = query == null ? null : findGroup(query, result);
    return [
      SectionHeader(
        'Resultado',
        trailing: IconButton(
          tooltip: 'Copiar toda la distribución',
          icon: const Icon(Icons.copy_all_rounded),
          onPressed: () => copyToClipboard(context, _summary(result)),
        ),
      ),
      Text(
        'Total distribuido: $total $item en ${result.length} grupos',
        style: theme.textTheme.titleSmall,
      ),
      const SizedBox(height: 12),
      if (_numbered)
        TextField(
          controller: _search,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Buscar un número',
            prefixIcon: Icon(Icons.search_rounded),
          ),
          onChanged: (_) => setState(() {}),
        ),
      if (query != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Card(
            child: ListTile(
              leading: Icon(
                found == null
                    ? Icons.block_rounded
                    : Icons.check_circle_outline_rounded,
              ),
              title: Text(
                found == null
                    ? 'Este número no pertenece a la serie distribuida'
                    : 'N.º $query → ${found.groupName}',
              ),
              subtitle: found == null
                  ? null
                  : Text('Rango ${found.from}–${found.to}'),
            ),
          ),
        ),
      const SizedBox(height: 8),
      for (final (i, a) in result.indexed)
        Entrance(
          index: i,
          child: Card(
            margin: const EdgeInsets.only(top: 8),
            child: ListTile(
              selected: found?.groupId == a.groupId,
              title: Text(a.groupName),
              subtitle: Text(
                _numbered
                    ? 'Desde ${a.from} hasta ${a.to} · ${a.count} $item'
                    : '${a.count} $item',
              ),
              trailing: IconButton(
                tooltip: 'Copiar ${a.groupName}',
                icon: const Icon(Icons.copy_rounded),
                onPressed: () => copyToClipboard(
                  context,
                  _numbered
                      ? '${a.groupName}: ${a.from} al ${a.to} (${a.count} $item)'
                      : '${a.groupName}: ${a.count} $item',
                ),
              ),
            ),
          ),
        ),
    ];
  }
}

sealed class _SheetChoice {
  const _SheetChoice();
}

class _OpenDistribution extends _SheetChoice {
  const _OpenDistribution(this.id);
  final String id;
}

class _CreateDistribution extends _SheetChoice {
  const _CreateDistribution();
}

/// «Mis distribuciones»: abrir, compartir o borrar las guardadas.
class _DistributionsSheet extends StatefulWidget {
  const _DistributionsSheet({required this.repo, required this.currentId});

  final DistributionRepository repo;
  final String? currentId;

  @override
  State<_DistributionsSheet> createState() => _DistributionsSheetState();
}

class _DistributionsSheetState extends State<_DistributionsSheet> {
  late Future<List<DocumentLoad<DistributionDraft>>> _items = widget.repo
      .list();

  Future<void> _delete(String id, String title) async {
    final ok = await confirmDestructive(
      context,
      title: '¿Borrar «$title»?',
      message: 'Se borrará del teléfono. No se puede deshacer.',
      confirmLabel: 'Borrar',
    );
    if (!ok) return;
    await widget.repo.delete(id);
    if (!mounted) return;
    setState(() {
      _items = widget.repo.list();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      minChildSize: 0.35,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Mis distribuciones',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: () =>
                      Navigator.pop(context, const _CreateDistribution()),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Nueva'),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder(
              future: _items,
              builder: (context, snap) {
                final items = snap.data;
                if (items == null) return const Center(child: AppLoader());
                return ListView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                  children: [
                    for (final (i, item) in items.indexed)
                      Entrance(index: i, child: _tile(context, item)),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, DocumentLoad<DistributionDraft> item) {
    final theme = Theme.of(context);
    switch (item) {
      case DocumentLoaded(value: final d):
        final current = d.id == widget.currentId;
        final result = d.result();
        final numbered = d.mode == DistributionMode.numbered;
        final itemName = distributionItemOrDefault(d.item);
        final range = numbered
            ? 'del ${d.start.trim()} al ${d.end.trim()}'
            : '${d.end.trim()} en total';
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          color: current ? theme.colorScheme.secondaryContainer : null,
          child: ListTile(
            leading: Icon(
              numbered
                  ? Icons.format_list_numbered_rounded
                  : Icons.pin_outlined,
              color: theme.colorScheme.secondary,
            ),
            title: Text(d.title),
            subtitle: Text(
              '${_capitalize(itemName)} $range · ${d.names.length} grupos'
              '${result == null ? ' · sin distribuir' : ''}'
              '${current ? ' · abierta' : ''}',
            ),
            onTap: () => Navigator.pop(context, _OpenDistribution(d.id)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (result != null)
                  IconButton(
                    tooltip: 'Compartir ${d.title} por WhatsApp',
                    icon: const Icon(Icons.share_rounded),
                    onPressed: () => shareViaWhatsApp(
                      allocationsSummary(result, item: itemName, mode: d.mode),
                      subject: d.title,
                    ),
                  ),
                IconButton(
                  tooltip: 'Borrar ${d.title}',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => _delete(d.id, d.title),
                ),
              ],
            ),
          ),
        );
      case DocumentCorrupt(:final id):
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: const Icon(Icons.report_problem_outlined),
            title: const Text('Distribución dañada'),
            subtitle: const Text('No se puede leer. Puedes borrarla.'),
            trailing: IconButton(
              tooltip: 'Borrar distribución dañada',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => _delete(id, 'Distribución dañada'),
            ),
          ),
        );
      case DocumentMissing():
        return const SizedBox.shrink();
    }
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
