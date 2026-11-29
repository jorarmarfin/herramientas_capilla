import 'dart:math';

import '../../../core/storage/json_document_store.dart';
import '../../../core/utils/ids.dart' as ids;
import '../../../core/utils/text_utils.dart';

const int kMaxRaffleParticipants = 1000;

enum RaffleStatus { draft, active, completed }

/// Libre: se escriben los nombres. Grupos: participan grupos de «Mis grupos».
enum RaffleKind {
  free('Libre', 'Escribe los nombres de personas o grupos'),
  groups('De mis grupos', 'Participan los grupos de tu capilla');

  const RaffleKind(this.label, this.hint);
  final String label;
  final String hint;
}

class Participant {
  const Participant({required this.id, required this.name});
  final String id;
  final String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
  factory Participant.fromJson(Map<String, dynamic> j) =>
      Participant(id: j['id'] as String, name: j['name'] as String);
}

class RaffleDraw {
  const RaffleDraw({
    required this.participantId,
    required this.position,
    required this.drawnAt,
  });

  final String participantId;

  /// 1.º, 2.º…
  final int position;
  final DateTime drawnAt;

  Map<String, dynamic> toJson() => {
    'participantId': participantId,
    'position': position,
    'drawnAt': drawnAt.millisecondsSinceEpoch,
  };

  factory RaffleDraw.fromJson(Map<String, dynamic> j) => RaffleDraw(
    participantId: j['participantId'] as String,
    position: j['position'] as int,
    drawnAt: DateTime.fromMillisecondsSinceEpoch(j['drawnAt'] as int),
  );
}

/// Sesión de sorteo (SPEC §7). Inmutable: cada operación devuelve una copia.
class RaffleSession {
  RaffleSession({
    required this.id,
    required this.title,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.kind = RaffleKind.free,
    required List<Participant> participants,
    required List<String> remainingIds,
    required List<RaffleDraw> draws,
  }) : participants = List.unmodifiable(participants),
       remainingIds = List.unmodifiable(remainingIds),
       draws = List.unmodifiable(draws);

  factory RaffleSession.empty(
    String id,
    DateTime now, {
    String title = '',
    RaffleKind kind = RaffleKind.free,
  }) => RaffleSession(
    id: id,
    title: title.trim(),
    kind: kind,
    status: RaffleStatus.draft,
    createdAt: now,
    updatedAt: now,
    participants: const [],
    remainingIds: const [],
    draws: const [],
  );

  final String id;
  final String title;
  final RaffleStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final RaffleKind kind;
  final List<Participant> participants;
  final List<String> remainingIds;
  final List<RaffleDraw> draws;

  /// Nombre a mostrar (sorteos antiguos podían no tener nombre).
  String get displayTitle => title.isEmpty ? 'Sorteo sin nombre' : title;

  Participant participant(String id) =>
      participants.firstWhere((p) => p.id == id);

  List<Participant> get remaining => remainingIds.map(participant).toList();

  bool get canDraw => status == RaffleStatus.active && remainingIds.isNotEmpty;

  RaffleSession copyWith({
    String? title,
    RaffleStatus? status,
    DateTime? updatedAt,
    List<Participant>? participants,
    List<String>? remainingIds,
    List<RaffleDraw>? draws,
  }) => RaffleSession(
    id: id,
    title: title ?? this.title,
    status: status ?? this.status,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    kind: kind,
    participants: participants ?? this.participants,
    remainingIds: remainingIds ?? this.remainingIds,
    draws: draws ?? this.draws,
  );

  Map<String, dynamic> toJson() => {
    'v': 1,
    'id': id,
    'title': title,
    'status': status.name,
    'kind': kind.name,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'updatedAt': updatedAt.millisecondsSinceEpoch,
    'participants': participants.map((p) => p.toJson()).toList(),
    'remainingIds': remainingIds,
    'draws': draws.map((d) => d.toJson()).toList(),
  };

  /// Lanza [FormatException] si el JSON no cumple las invariantes.
  factory RaffleSession.fromJson(Map<String, dynamic> j) {
    checkDocumentVersion(j, 1);
    final session = RaffleSession(
      id: j['id'] as String,
      title: j['title'] as String,
      status: RaffleStatus.values.byName(j['status'] as String),
      createdAt: DateTime.fromMillisecondsSinceEpoch(j['createdAt'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(j['updatedAt'] as int),
      // Sorteos anteriores no tenían tipo: eran libres.
      kind: RaffleKind.values.firstWhere(
        (k) => k.name == j['kind'],
        orElse: () => RaffleKind.free,
      ),
      participants: (j['participants'] as List)
          .map((e) => Participant.fromJson(e as Map<String, dynamic>))
          .toList(),
      remainingIds: (j['remainingIds'] as List).cast<String>(),
      draws: (j['draws'] as List)
          .map((e) => RaffleDraw.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
    final problem = session.invariantViolation();
    if (problem != null) throw FormatException(problem);
    return session;
  }

  /// `null` si se cumplen las invariantes del SPEC §7.
  String? invariantViolation() {
    final ids = participants.map((p) => p.id).toList();
    final idSet = ids.toSet();
    if (idSet.length != ids.length) return 'IDs de participantes repetidos';
    final drawnIds = draws.map((d) => d.participantId).toList();
    final remainingSet = remainingIds.toSet();
    final drawnSet = drawnIds.toSet();
    if (remainingSet.length != remainingIds.length) {
      return 'Pendientes repetidos';
    }
    if (drawnSet.length != drawnIds.length) return 'Sorteados repetidos';
    if (remainingSet.intersection(drawnSet).isNotEmpty) {
      return 'Pendientes y sorteados no son disjuntos';
    }
    if (status != RaffleStatus.draft &&
        !_setEquals(remainingSet.union(drawnSet), idSet)) {
      return 'Pendientes y sorteados no cubren a todos los participantes';
    }
    for (var i = 0; i < draws.length; i++) {
      if (draws[i].position != i + 1) return 'Posiciones no consecutivas';
    }
    if (status == RaffleStatus.draft && draws.isNotEmpty) {
      return 'Borrador con extracciones';
    }
    if (status == RaffleStatus.completed && remainingIds.isNotEmpty) {
      return 'Sorteo finalizado con pendientes';
    }
    return null;
  }

  static bool _setEquals(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);
}

/// Validación de nombre nuevo o editado. `null` si es válido.
String? validateParticipantName(
  String name,
  List<Participant> existing, {
  String? editingId,
}) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return 'Escribe un nombre';
  final key = foldForSearch(trimmed);
  for (final p in existing) {
    if (p.id != editingId && foldForSearch(p.name) == key) {
      return '«$trimmed» ya está en la lista. Agrega un identificador '
          '(ej. ${trimmed.split(' ').first} P.)';
    }
  }
  return null;
}

class AddParticipantsResult {
  const AddParticipantsResult(this.session, this.added, this.rejected);
  final RaffleSession session;
  final int added;

  /// Nombre → motivo.
  final Map<String, String> rejected;
}

/// Operaciones puras sobre la sesión. La fuente aleatoria se inyecta.
class RaffleEngine {
  RaffleEngine({Random? random, String Function()? newId})
    : _random = random ?? Random.secure(),
      _newId = newId ?? ids.newId;

  final Random _random;
  final String Function() _newId;

  void _requireDraft(RaffleSession s) {
    if (s.status != RaffleStatus.draft) {
      throw StateError('Solo se puede editar antes de iniciar el sorteo');
    }
  }

  AddParticipantsResult addParticipants(
    RaffleSession s,
    List<String> names,
    DateTime now,
  ) {
    _requireDraft(s);
    final list = [...s.participants];
    final rejected = <String, String>{};
    for (final raw in names) {
      final name = raw.trim();
      if (name.isEmpty) continue;
      if (list.length >= kMaxRaffleParticipants) {
        rejected[name] = 'Máximo $kMaxRaffleParticipants participantes';
        continue;
      }
      final error = validateParticipantName(name, list);
      if (error != null) {
        rejected[name] = error;
        continue;
      }
      list.add(Participant(id: _newId(), name: name));
    }
    return AddParticipantsResult(
      s.copyWith(participants: list, updatedAt: now),
      list.length - s.participants.length,
      rejected,
    );
  }

  RaffleSession renameParticipant(
    RaffleSession s,
    String id,
    String name,
    DateTime now,
  ) {
    _requireDraft(s);
    final error = validateParticipantName(name, s.participants, editingId: id);
    if (error != null) throw ArgumentError(error);
    return s.copyWith(
      participants: [
        for (final p in s.participants)
          p.id == id ? Participant(id: id, name: name.trim()) : p,
      ],
      updatedAt: now,
    );
  }

  RaffleSession removeParticipant(RaffleSession s, String id, DateTime now) {
    _requireDraft(s);
    return s.copyWith(
      participants: s.participants.where((p) => p.id != id).toList(),
      updatedAt: now,
    );
  }

  RaffleSession setTitle(RaffleSession s, String title, DateTime now) =>
      s.copyWith(title: title.trim(), updatedAt: now);

  /// draft → active. Requiere al menos un participante.
  RaffleSession start(RaffleSession s, DateTime now) {
    _requireDraft(s);
    if (s.participants.isEmpty) {
      throw StateError('Agrega al menos un participante');
    }
    return s.copyWith(
      status: RaffleStatus.active,
      remainingIds: s.participants.map((p) => p.id).toList(),
      draws: const [],
      updatedAt: now,
    );
  }

  /// Extrae un pendiente con índice uniforme. Si tras la extracción queda
  /// uno solo, ya no hace falta sortearlo: sale último en la misma operación
  /// y el sorteo termina. El sorteado es `draws[s.draws.length]` (con un
  /// solo pendiente, ese mismo).
  RaffleSession drawNext(RaffleSession s, DateTime now) {
    if (!s.canDraw) throw StateError('No hay participantes pendientes');
    final remaining = [...s.remainingIds];
    final index = _random.nextInt(remaining.length);
    final selected = remaining.removeAt(index);
    final draws = [
      ...s.draws,
      RaffleDraw(
        participantId: selected,
        position: s.draws.length + 1,
        drawnAt: now,
      ),
    ];
    if (remaining.length == 1) {
      draws.add(
        RaffleDraw(
          participantId: remaining.removeLast(),
          position: draws.length + 1,
          drawnAt: now,
        ),
      );
    }
    return s.copyWith(
      remainingIds: remaining,
      draws: draws,
      status: remaining.isEmpty ? RaffleStatus.completed : RaffleStatus.active,
      updatedAt: now,
    );
  }

  /// Vuelve a borrador con los mismos participantes.
  RaffleSession reset(RaffleSession s, DateTime now) => s.copyWith(
    status: RaffleStatus.draft,
    remainingIds: const [],
    draws: const [],
    updatedAt: now,
  );
}

const int kMaxRaffleTitleLength = 80;

/// El sorteo debe tener nombre para distinguirlo en la lista.
String? validateRaffleTitle(String title) {
  final t = title.trim();
  if (t.isEmpty) return 'Ponle un nombre al sorteo';
  if (t.length > kMaxRaffleTitleLength) {
    return 'Máximo $kMaxRaffleTitleLength caracteres';
  }
  return null;
}

String raffleStatusLabel(RaffleStatus s) => switch (s) {
  RaffleStatus.draft => 'Borrador',
  RaffleStatus.active => 'En curso',
  RaffleStatus.completed => 'Finalizado',
};

/// Mensaje para WhatsApp (usa *negrita* y _cursiva_ de WhatsApp).
String raffleShareText(RaffleSession s) {
  String two(int v) => v.toString().padLeft(2, '0');
  final d = s.updatedAt;
  final date = '${two(d.day)}/${two(d.month)}/${d.year}';
  return [
    '*🎲 Sorteo: ${s.displayTitle}*',
    '📅 $date · ${raffleStatusLabel(s.status)}',
    s.kind == RaffleKind.groups
        ? '👥 ${s.participants.length} grupos participantes'
        : '👥 ${s.participants.length} participantes',
    '',
    if (s.draws.isEmpty)
      'Aún no hay extracciones.'
    else ...[
      '*Orden de salida*',
      for (final dr in s.draws)
        '${dr.position}.º ${s.participant(dr.participantId).name}',
    ],
    if (s.status == RaffleStatus.active && s.remainingIds.isNotEmpty) ...[
      '',
      '*Pendientes:* ${s.remaining.map((p) => p.name).join(', ')}',
    ],
    if (s.status == RaffleStatus.draft) ...[
      '*Participantes:* ${s.participants.map((p) => p.name).join(', ')}',
    ],
    '',
    '_Enviado desde Herramientas Capilla_',
  ].join('\n');
}

String raffleSummary(RaffleSession s) {
  final title = s.displayTitle;
  return [
    title,
    '${s.participants.length} participantes · ${s.draws.length} sorteados'
        '${s.status == RaffleStatus.completed ? ' · Sorteo finalizado' : ''}',
    '',
    for (final d in s.draws)
      '${d.position}.º ${s.participant(d.participantId).name}',
    if (s.remainingIds.isNotEmpty && s.status != RaffleStatus.draft) ...[
      '',
      'Pendientes: ${s.remaining.map((p) => p.name).join(', ')}',
    ],
  ].join('\n');
}
