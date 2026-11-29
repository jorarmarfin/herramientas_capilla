import 'package:flutter/material.dart';
import 'package:herramientas_capilla/app/main_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/app/tool_registry.dart';
import 'package:herramientas_capilla/core/storage/preferences_store.dart';
import 'package:herramientas_capilla/features/home/presentation/widgets/tool_grid.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('muestra título, subtítulo, categorías y herramientas', (
    tester,
  ) async {
    await pumpTestApp(tester);
    expect(find.text('Herramientas Capilla'), findsOneWidget);
    expect(
      find.text('Pequeñas herramientas para grandes servicios'),
      findsOneWidget,
    );
    expect(find.text('Sorteos'), findsOneWidget);
    for (final label in [
      ...ToolCategory.values.map((c) => c.label),
      'Rosarios',
    ]) {
      await tester.scrollUntilVisible(
        find.text(label),
        200,
        scrollable: mainScrollable(),
      );
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('la búsqueda filtra sin distinguir tildes', (tester) async {
    await pumpTestApp(tester);
    await tester.enterText(find.byType(TextField), 'cronometro');
    await tester.pumpAndSettle();
    expect(find.text('Cronómetro'), findsOneWidget);
    expect(find.text('Sorteos'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Sin resultados'), findsOneWidget);
  });

  testWidgets('marcar favorito aparece en la pestaña Favoritos', (
    tester,
  ) async {
    final prefs = InMemoryPreferencesStore();
    await pumpTestApp(tester, prefs: prefs);

    await tester.tap(find.text('Favoritos'));
    await tester.pumpAndSettle();
    expect(find.text('Aún no tienes favoritos'), findsOneWidget);

    await tester.tap(find.byTooltip('Inicio'));
    await tester.pumpAndSettle();
    // La primera tarjeta visible es «Mis grupos» (Organización).
    await tester.tap(find.byTooltip('Agregar a favoritos').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Quitar de favoritos'), findsOneWidget);
    expect(await prefs.getStringList('favorite_tool_ids'), ['chapel_groups']);

    await tester.tap(find.text('Favoritos'));
    await tester.pumpAndSettle();
    expect(find.text('Mis grupos'), findsOneWidget);
    expect(find.text('Sorteos'), findsNothing);
  });

  testWidgets('abrir una herramienta y volver', (tester) async {
    await pumpTestApp(tester);
    await tester.tap(find.text('Sorteos'));
    await tester.pumpAndSettle();
    expect(find.text('Nuevo sorteo'), findsOneWidget);
    expect(find.byType(AppBottomNav), findsNothing);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(AppBottomNav), findsOneWidget);
  });

  testWidgets('G02: pantalla estrecha y fuente ampliada sin desbordes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpTestApp(tester);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Rosarios'),
      300,
      scrollable: mainScrollable(),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('columnas adaptables', () {
    expect(ToolGrid.columnsFor(300, 1), 1);
    expect(ToolGrid.columnsFor(400, 1), 2);
    expect(ToolGrid.columnsFor(400, 2), 1);
    expect(ToolGrid.columnsFor(1000, 1), 3);
  });
}
