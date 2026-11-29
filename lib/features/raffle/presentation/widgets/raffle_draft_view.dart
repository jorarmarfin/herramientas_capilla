import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/clipboard.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../chapel_groups/presentation/widgets/group_picker.dart';
import '../../domain/raffle.dart';
import '../providers/raffle_controller.dart';

/// Configuración del sorteo: motivo y participantes.
class RaffleDraftView extends ConsumerStatefulWidget {
  const RaffleDraftView({
    super.key,
    required this.raffleId,
    required this.session,
  });
  final String raffleId;
  final RaffleSession session;

  @override
  ConsumerState<RaffleDraftView> createState() => _RaffleDraftViewState();
}

class _RaffleDraftViewState extends ConsumerState<RaffleDraftView> {
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  String? _nameError;

  late final RaffleController _controller = ref.read(
    raffleControllerProvider(widget.raffleId).notifier,
  );

  @override
  void initState() {
    super.initState();
    _controller; // captura el notifier mientras ref es válido
  }

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final error = validateParticipantName(
      _name.text,
      widget.session.participants,
    );
    if (error != null) {
      setState(() => _nameError = error);
      return;
    }
    if (widget.session.participants.length >= kMaxRaffleParticipants) {
      setState(() => _nameError = 'Máximo $kMaxRaffleParticipants');
      return;
    }
    try {
      await _controller.addParticipants([_name.text]);
      _name.clear();
      setState(() => _nameError = null);
      _nameFocus.requestFocus();
    } catch (_) {
      if (mounted) showMessage(context, 'No se pudo guardar');
    }
  }

  Future<void> _paste() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pegar participantes'),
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
            child: const Text('Agregar'),
          ),
        ],
      ),
    );
    if (text == null) return;
    final result = await _controller.addParticipants(parseNameLines(text));
    if (!mounted) return;
    final rejected = result.rejected;
    if (rejected.isEmpty) {
      showMessage(context, 'Se agregaron ${result.added} participantes');
    } else {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Se agregaron ${result.added}'),
          content: SingleChildScrollView(
            child: Text(
              'No se agregaron:\n'
              '${rejected.entries.map((e) => '• ${e.key}: ${e.value}').join('\n')}',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _rename(Participant p) async {
    final controller = TextEditingController(text: p.name);
    String? error;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Editar participante'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(errorText: error, errorMaxLines: 3),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final e = validateParticipantName(
                  controller.text,
                  widget.session.participants,
                  editingId: p.id,
                );
                if (e != null) {
                  setLocal(() => error = e);
                } else {
                  Navigator.pop(context, controller.text);
                }
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (name != null) await _controller.renameParticipant(p.id, name);
  }

  Future<void> _remove(Participant p) async {
    final before = widget.session;
    await _controller.removeParticipant(p.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('«${p.name}» eliminado'),
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () => _controller.restoreParticipants(before),
          ),
        ),
      );
  }

  Future<void> _addFromGroups() async {
    final groups = await pickChapelGroups(
      context,
      title: 'Agregar de mis grupos',
      alreadyUsed: widget.session.participants.map((p) => p.name),
    );
    if (groups == null || groups.isEmpty) return;
    try {
      final r = await _controller.addParticipants(
        groups.map((g) => g.name).toList(),
      );
      if (mounted) showMessage(context, 'Se agregaron ${r.added} grupos');
    } catch (_) {
      if (mounted) showMessage(context, 'No se pudo guardar');
    }
  }

  Future<void> _start() async {
    try {
      await _controller.start();
    } catch (_) {
      if (mounted) showMessage(context, 'No se pudo iniciar el sorteo');
    }
  }

  @override
  Widget build(BuildContext context) {
    final participants = widget.session.participants;
    final byGroups = widget.session.kind == RaffleKind.groups;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Chip(
          avatar: Icon(
            byGroups ? Icons.diversity_3_outlined : Icons.edit_note_rounded,
            size: 18,
          ),
          label: Text('Sorteo ${widget.session.kind.label.toLowerCase()}'),
        ),
        SectionHeader(
          byGroups
              ? 'Grupos participantes (${participants.length})'
              : 'Participantes (${participants.length})',
          trailing: byGroups
              ? null
              : TextButton.icon(
                  onPressed: _paste,
                  icon: const Icon(Icons.content_paste_rounded),
                  label: const Text('Pegar lista'),
                ),
        ),
        if (!byGroups)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _name,
                  focusNode: _nameFocus,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'Nombre de persona o grupo',
                    errorText: _nameError,
                    errorMaxLines: 3,
                  ),
                  onChanged: (_) {
                    if (_nameError != null) setState(() => _nameError = null);
                  },
                  onSubmitted: (_) => _add(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Agregar participante',
                onPressed: _add,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: byGroups
              ? FilledButton.tonalIcon(
                  onPressed: _addFromGroups,
                  icon: const Icon(Icons.diversity_3_outlined),
                  label: const Text('Agregar de mis grupos'),
                )
              : TextButton.icon(
                  onPressed: _addFromGroups,
                  icon: const Icon(Icons.diversity_3_outlined),
                  label: const Text('Traer de mis grupos'),
                ),
        ),
        const SizedBox(height: 8),
        if (participants.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              byGroups
                  ? 'Elige al menos un grupo para iniciar el sorteo.'
                  : 'Agrega al menos un participante para iniciar el sorteo.',
              textAlign: TextAlign.center,
            ),
          )
        else
          for (final (i, p) in participants.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(child: Text('${i + 1}')),
              title: Text(p.name),
              onTap: () => _rename(p),
              trailing: IconButton(
                tooltip: 'Eliminar ${p.name}',
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => _remove(p),
              ),
            ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: participants.isEmpty ? null : _start,
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Iniciar sorteo'),
        ),
        if (participants.isNotEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Al iniciar, la lista queda bloqueada para mantener la '
              'coherencia del resultado.',
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}
