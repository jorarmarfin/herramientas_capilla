import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/features/checklist/data/checklist_repository.dart';
import 'package:herramientas_capilla/features/checklist/domain/checklist.dart';

import '../../helpers/test_app.dart';

void main() {
  late ChecklistRepository repo;
  setUp(() async => repo = ChecklistRepository(await openTestDatabase()));

  test('lista vacía muestra 0/0 y 0 % sin división por cero', () {
    const p = ChecklistProgress(0, 0);
    expect(p.percent, 0);
    expect(p.fraction, 0);
    expect(p.toString(), '0/0');
  });

  test('marcar 3 de 5 muestra 60 %; reabrir conserva estados', () async {
    final id = await repo.create('Misa', items: ['a', 'b', 'c', 'd', 'e']);
    var list = (await repo.load(id))!;
    for (final item in list.items.take(3)) {
      list = await repo.updateItem(id, item.copyWith(done: true));
    }
    expect(list.progress.percent, 60);
    final reopened = await ChecklistRepository((await openTestDatabase()))
        .load(id);
    expect(reopened, isNull); // otra base: confirma aislamiento
    final again = (await repo.load(id))!;
    expect(again.items.where((i) => i.done).length, 3);
    expect((await repo.list()).single.progress.percent, 60);
  });

  test('duplicar crea IDs nuevos y cero completadas', () async {
    final id = await repo.create('Reunión', items: ['a', 'b']);
    final src = (await repo.load(id))!;
    await repo.updateItem(id, src.items.first.copyWith(done: true));
    final copyId = await repo.duplicate(id);
    final copy = (await repo.load(copyId))!;
    expect(copy.id, isNot(id));
    expect(copy.items.map((i) => i.text), ['a', 'b']);
    expect(copy.items.where((i) => i.done), isEmpty);
    final srcIds = src.items.map((i) => i.id).toSet();
    expect(copy.items.any((i) => srcIds.contains(i.id)), isFalse);
  });

  test('agregar, editar notas, reordenar, borrar y deshacer', () async {
    final id = await repo.create('X', items: ['uno', 'dos', 'tres']);
    var list = await repo.addItem(id, 'cuatro');
    expect(list.items.last.text, 'cuatro');
    list = await repo.updateItem(
      id,
      list.items.first.copyWith(notes: () => 'Llevar velas'),
    );
    expect(list.items.first.notes, 'Llevar velas');
    list = await repo.reorder(
      id,
      list.items.reversed.map((i) => i.id).toList(),
    );
    expect(list.items.map((i) => i.text), ['cuatro', 'tres', 'dos', 'uno']);
    final removed = list.items[1];
    list = await repo.deleteItem(id, removed.id);
    expect(list.items.length, 3);
    list = await repo.restoreItem(id, removed);
    expect(list.items.map((i) => i.text), ['cuatro', 'tres', 'dos', 'uno']);
  });

  test('filtros y archivado', () async {
    final id = await repo.create('X', items: ['a', 'b']);
    var list = (await repo.load(id))!;
    list = await repo.updateItem(id, list.items.first.copyWith(done: true));
    expect(filterItems(list.items, ChecklistFilter.pending).single.text, 'b');
    expect(filterItems(list.items, ChecklistFilter.done).single.text, 'a');
    list = await repo.updateInfo(id, archived: true);
    expect(list.archived, isTrue);
    await repo.delete(id);
    expect(await repo.list(), isEmpty);
  });

  test('plantillas iniciales disponibles', () {
    expect(
      kChecklistTemplates.map((t) => t.name),
      contains('Preparación de misa'),
    );
    expect(
      kChecklistTemplates.first.items,
      containsAll(['Revisar materiales', 'Probar el sonido']),
    );
  });
}
