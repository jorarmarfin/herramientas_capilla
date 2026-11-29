import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/share.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/corrupt_data_view.dart';
import '../../../../core/widgets/entrance.dart';
import '../../../../core/widgets/section_header.dart';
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
  bool _loaded = false;
  bool _corrupt = false;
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

  Future<void> _load() async {
    final repo = await ref.read(distributionRepositoryProvider.future);
    final load = await repo.load();
    if (!mounted) return;
    _repo = repo;
    switch (load) {
      case DocumentCorrupt():
        setState(() {
          _corrupt = true;
          _loaded = true;
        });
        return;
      case DocumentLoaded(:final value):
        _apply(value);
      case DocumentMissing():
        _apply(const DistributionDraft());
    }
  }

  void _apply(DistributionDraft draft) {
    setState(() {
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
    if (_loaded && !_corrupt) _repo?.save(_draft()).catchError((_) {});
    for (final c in [_start, _end, _count, _search, _item]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _numbered => _mode == DistributionMode.numbered;

  /// Lo que se reparte (plural), p. ej. «sobres», «panes».
  String get _itemName => distributionItemOrDefault(_item.text);

  DistributionDraft _draft() => DistributionDraft(
    item: _item.text,
    mode: _mode,
    start: _start.text,
    end: _end.text,
    names: _names,
    calculated: _result != null,
  );

  void _scheduleSave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(
      const Duration(milliseconds: 400),
      () => _repo?.save(_draft()),
    );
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

  Future<void> _newDistribution() async {
    final ok = await confirmDestructive(
      context,
      title: '¿Nueva distribución?',
      message: 'Se reemplazarán los datos actuales por los valores iniciales.',
      confirmLabel: 'Nueva',
    );
    if (!ok) return;
    _apply(const DistributionDraft());
    _repo?.save(_draft());
  }

  String _summary(List<EnvelopeAllocation> result) =>
      allocationsSummary(result, item: _itemName, mode: _mode);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Distribución'),
        actions: [
          if (_loaded && !_corrupt && _result != null)
            IconButton(
              tooltip: 'Compartir por WhatsApp',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => shareViaWhatsApp(
                _summary(_result!),
                subject: 'Distribución de $_itemName',
              ),
            ),
          IconButton(
            tooltip: 'Nueva distribución',
            icon: const Icon(Icons.restart_alt_rounded),
            onPressed: _loaded && !_corrupt ? _newDistribution : null,
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: AppLoader())
          : _corrupt
          ? CorruptDataView(
              what: 'la distribución guardada',
              onReset: () async {
                await _repo?.reset();
                _apply(const DistributionDraft());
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
