import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/dates.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/date_picker_field.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../data/rosary_repository.dart';
import '../../domain/rosary.dart';
import '../providers/rosary_providers.dart';

const kRosaryRoute = '/herramientas/rosarios';

class RosaryListScreen extends ConsumerStatefulWidget {
  const RosaryListScreen({super.key});

  @override
  ConsumerState<RosaryListScreen> createState() => _RosaryListScreenState();
}

class _RosaryListScreenState extends ConsumerState<RosaryListScreen> {
  CampaignStatus _status = CampaignStatus.active;

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(rosaryListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Rosarios')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final data = await showCampaignDialog(context);
          if (data == null) return;
          final repo = await ref.read(rosaryRepositoryProvider.future);
          final id = await repo.create(
            title: data.title,
            intention: data.intention,
            target: data.target,
            startDate: data.startDate,
          );
          ref.invalidate(rosaryListProvider);
          if (context.mounted) context.push('$kRosaryRoute/$id');
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva campaña'),
      ),
      body: list.when(
        loading: () => const Center(child: AppLoader()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudieron cargar las campañas',
        ),
        data: (items) {
          final visible = items.where((c) => c.status == _status).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              SegmentedButton<CampaignStatus>(
                segments: const [
                  ButtonSegment(
                    value: CampaignStatus.active,
                    label: Text('Activas'),
                  ),
                  ButtonSegment(
                    value: CampaignStatus.finished,
                    label: Text('Finalizadas'),
                  ),
                ],
                selected: {_status},
                onSelectionChanged: (s) => setState(() => _status = s.first),
              ),
              const SizedBox(height: 8),
              if (visible.isEmpty)
                EmptyState(
                  icon: Icons.volunteer_activism_outlined,
                  title: _status == CampaignStatus.active
                      ? 'Sin campañas activas'
                      : 'Sin campañas finalizadas',
                  message: _status == CampaignStatus.active
                      ? 'Crea una campaña para registrar los rosarios rezados '
                            'por una intención comunitaria.'
                      : null,
                )
              else
                CampaignSummaryList(items: visible),
            ],
          );
        },
      ),
    );
  }
}

class CampaignSummaryList extends StatelessWidget {
  const CampaignSummaryList({super.key, required this.items});
  final List<CampaignSummary> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final c in items)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(c.title),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Desde ${formatDate(c.startDate)} · '
                    '${c.progress} rosarios',
                  ),
                  if (c.progress.fraction != null) ...[
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: c.progress.fraction),
                  ],
                ],
              ),
              onTap: () => context.push('$kRosaryRoute/${c.id}'),
            ),
          ),
      ],
    );
  }
}

class CampaignData {
  const CampaignData(this.title, this.intention, this.target, this.startDate);
  final String title;
  final String? intention;
  final int? target;
  final DateTime startDate;
}

Future<CampaignData?> showCampaignDialog(
  BuildContext context, {
  RosaryCampaign? initial,
}) => showDialog<CampaignData>(
  context: context,
  builder: (_) => _CampaignDialog(initial: initial),
);

class _CampaignDialog extends StatefulWidget {
  const _CampaignDialog({this.initial});
  final RosaryCampaign? initial;

  @override
  State<_CampaignDialog> createState() => _CampaignDialogState();
}

class _CampaignDialogState extends State<_CampaignDialog> {
  late final _title = TextEditingController(text: widget.initial?.title ?? '');
  late final _intention = TextEditingController(
    text: widget.initial?.intention ?? '',
  );
  late final _target = TextEditingController(
    text: widget.initial?.target?.toString() ?? '',
  );
  late DateTime _start = widget.initial?.startDate ?? DateTime.now();
  String? _titleError;
  String? _targetError;

  @override
  void dispose() {
    _title.dispose();
    _intention.dispose();
    _target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? 'Nueva campaña' : 'Editar campaña'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _title,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Nombre de la campaña',
                errorText: _titleError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _intention,
              textCapitalization: TextCapitalization.sentences,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Intención (opcional)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _target,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Meta de rosarios (opcional)',
                errorText: _targetError,
              ),
            ),
            const SizedBox(height: 12),
            DatePickerField(
              label: 'Fecha de inicio',
              value: _start,
              onChanged: (d) => setState(() => _start = d),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final target = _target.text.trim().isEmpty
                ? null
                : parsePositiveInt(_target.text);
            setState(() {
              _titleError = _title.text.trim().isEmpty
                  ? 'Escribe un nombre'
                  : null;
              _targetError = _target.text.trim().isNotEmpty && target == null
                  ? 'Entero positivo'
                  : null;
            });
            if (_titleError != null || _targetError != null) return;
            Navigator.pop(
              context,
              CampaignData(_title.text.trim(), _intention.text, target, _start),
            );
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
