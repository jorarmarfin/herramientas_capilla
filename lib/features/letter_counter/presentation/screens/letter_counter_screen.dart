import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/clipboard.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/section_header.dart';
import '../../data/letter_counter_repository.dart';
import '../../domain/letter_counter.dart';
import '../widgets/letter_tile.dart';

class LetterCounterScreen extends ConsumerStatefulWidget {
  const LetterCounterScreen({super.key});

  @override
  ConsumerState<LetterCounterScreen> createState() =>
      _LetterCounterScreenState();
}

class _LetterCounterScreenState extends ConsumerState<LetterCounterScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late final LetterCounterRepository _repo;

  bool _loaded = false;
  LetterCountOptions _options = const LetterCountOptions();
  LetterSort _sort = LetterSort.alphabetical;
  LetterCountResult _result = LetterCountResult.empty;
  Timer? _saveDebounce;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(letterCounterRepositoryProvider);
    _load();
  }

  Future<void> _load() async {
    final text = await _repo.loadText();
    final options = await _repo.loadOptions();
    final sort = await _repo.loadSort();
    if (!mounted) return;
    setState(() {
      _controller.text = text;
      _options = options;
      _sort = sort;
      _result = countLetters(text, options);
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    // Guardar al salir; un fallo aquí no debe romper el cierre de pantalla.
    if (_loaded) _repo.saveText(_controller.text).catchError((_) {});
    _controller.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onTextChanged(String text) {
    setState(() => _result = countLetters(text, _options));
    _saveDebounce?.cancel();
    _saveDebounce = Timer(
      const Duration(milliseconds: 500),
      () => _repo.saveText(text),
    );
  }

  void _setOptions(LetterCountOptions options) {
    setState(() {
      _options = options;
      _result = countLetters(_controller.text, options);
    });
    _repo.saveOptions(options);
  }

  void _clear() {
    final previous = _controller.text;
    if (previous.isEmpty) return;
    _controller.clear();
    _onTextChanged('');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Texto borrado'),
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () {
              _controller.text = previous;
              _onTextChanged(previous);
            },
          ),
        ),
      );
  }

  void _edit() {
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contador de letras'),
        actions: [
          IconButton(
            tooltip: 'Copiar resumen',
            icon: const Icon(Icons.copy_rounded),
            onPressed: _result.isEmpty
                ? null
                : () => copyToClipboard(context, _result.summary(_sort)),
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: AppLoader())
          : ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                TextField(
                  controller: _controller,
                  focusNode: _focus,
                  minLines: 3,
                  maxLines: 8,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Escribe o pega tu texto',
                    alignLabelWithHint: true,
                    suffixIcon: IconButton(
                      tooltip: 'Limpiar texto',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: _clear,
                    ),
                  ),
                  onChanged: _onTextChanged,
                ),
                const SizedBox(height: 12),
                _OptionsPanel(options: _options, onChanged: _setOptions),
                const SectionHeader('Resultado'),
                ..._buildResult(context),
              ],
            ),
    );
  }

  List<Widget> _buildResult(BuildContext context) {
    final theme = Theme.of(context);
    if (_result.exceedsLimit) {
      return [
        Card(
          child: ListTile(
            leading: Icon(
              Icons.warning_amber_rounded,
              color: theme.colorScheme.error,
            ),
            title: const Text('El texto es demasiado largo'),
            subtitle: Text(
              'Tiene ${_result.graphemeCount} caracteres; el máximo es '
              '$kLetterCounterMaxGraphemes. Divide el texto para contarlo.',
            ),
          ),
        ),
      ];
    }
    if (_result.isEmpty) {
      return [
        EmptyState(
          icon: Icons.text_fields_rounded,
          title: 'Aún no hay letras para contar',
          message: _controller.text.trim().isEmpty
              ? 'Escribe una frase o título y verás cuántas piezas recortar.'
              : 'El texto no tiene caracteres incluidos con las opciones '
                    'actuales.',
        ),
      ];
    }
    return [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.colorScheme.secondary.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Wrap(
          spacing: 16,
          runSpacing: 4,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              'Σ Total de piezas: ${_result.total}',
              style: theme.textTheme.titleMedium,
            ),
            Text(
              '${_result.distinct} distintos',
              style: theme.textTheme.titleSmall,
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: SegmentedButton<LetterSort>(
              segments: const [
                ButtonSegment(
                  value: LetterSort.alphabetical,
                  label: Text('A–Z'),
                  icon: Icon(Icons.sort_by_alpha_rounded),
                ),
                ButtonSegment(
                  value: LetterSort.countDesc,
                  label: Text('Cantidad'),
                  icon: Icon(Icons.trending_down_rounded),
                ),
              ],
              selected: {_sort},
              onSelectionChanged: (s) {
                setState(() => _sort = s.first);
                _repo.saveSort(s.first);
              },
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final e in _result.sorted(_sort))
            LetterTile(character: e.key, count: e.value),
        ],
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: () => copyToClipboard(context, _result.summary(_sort)),
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copiar resumen'),
          ),
          OutlinedButton.icon(
            onPressed: _edit,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Editar'),
          ),
          OutlinedButton.icon(
            onPressed: _clear,
            icon: const Icon(Icons.backspace_outlined),
            label: const Text('Limpiar'),
          ),
        ],
      ),
    ];
  }
}

class _OptionsPanel extends StatelessWidget {
  const _OptionsPanel({required this.options, required this.onChanged});

  final LetterCountOptions options;
  final ValueChanged<LetterCountOptions> onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        title: const Text('Opciones'),
        leading: const Icon(Icons.tune_rounded),
        childrenPadding: const EdgeInsets.only(bottom: 8),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Agrupar Aa')),
                ButtonSegment(value: true, label: Text('Distinguir A/a')),
              ],
              selected: {options.caseSensitive},
              onSelectionChanged: (s) =>
                  onChanged(options.copyWith(caseSensitive: s.first)),
            ),
          ),
          SwitchListTile(
            title: const Text('Unificar letras con tilde'),
            subtitle: const Text(
              'Á→A, É→E, Í→I, Ó→O, Ú/Ü→U. La Ñ se mantiene.',
            ),
            value: options.unifyAccents,
            onChanged: (v) => onChanged(options.copyWith(unifyAccents: v)),
          ),
          SwitchListTile(
            title: const Text('Incluir números'),
            value: options.includeNumbers,
            onChanged: (v) => onChanged(options.copyWith(includeNumbers: v)),
          ),
          SwitchListTile(
            title: const Text('Incluir signos'),
            subtitle: const Text('Puntuación, símbolos y emojis'),
            value: options.includeSymbols,
            onChanged: (v) => onChanged(options.copyWith(includeSymbols: v)),
          ),
        ],
      ),
    );
  }
}
