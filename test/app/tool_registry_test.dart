import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/app/tool_registry.dart';

void main() {
  test('registra las herramientas del MVP y Comisiones', () {
    expect(toolRegistry.map((t) => t.id).toSet(), {
      'letter_counter',
      'number_distribution',
      'raffle',
      'attendance',
      'service_shifts',
      'collection_calculator',
      'checklist',
      'stopwatch',
      'contribution_calculator',
      'rosary_counter',
      'commissions',
      'chapel_groups',
      'activity_calendar',
    });
  });

  test('ids, rutas, órdenes e iconos son únicos', () {
    Set<Object> unique(Object Function(ToolDescriptor) f) =>
        toolRegistry.map(f).toSet();
    expect(unique((t) => t.id), hasLength(toolRegistry.length));
    expect(unique((t) => t.route), hasLength(toolRegistry.length));
    expect(unique((t) => t.order), hasLength(toolRegistry.length));
    expect(unique((t) => t.icon), hasLength(toolRegistry.length));
  });

  test('rutas absolutas bajo /herramientas/ y orden ascendente', () {
    for (final t in toolRegistry) {
      expect(t.route, startsWith('/herramientas/'));
    }
    final orders = toolRegistry.map((t) => t.order).toList();
    expect(orders, [...orders]..sort());
  });

  test('cada categoría tiene al menos una herramienta', () {
    for (final c in ToolCategory.values) {
      expect(toolRegistry.where((t) => t.category == c), isNotEmpty);
    }
  });

  test('toolById', () {
    expect(toolById('raffle')?.title, 'Sorteos');
    expect(toolById('no_existe'), isNull);
  });
}
