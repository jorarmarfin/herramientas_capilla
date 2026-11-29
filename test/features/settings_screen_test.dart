import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/core/storage/preferences_store.dart';

import '../helpers/test_app.dart';

void main() {
  testWidgets('borrar datos locales cancelado no borra nada', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prefs = InMemoryPreferencesStore();
    await prefs.setStringList('favorite_tool_ids', ['raffle']);
    await pumpTestApp(tester, prefs: prefs, initialLocation: '/ajustes');

    await tester.tap(find.text('Borrar datos locales'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(await prefs.getStringList('favorite_tool_ids'), ['raffle']);
  });

  testWidgets('borrar datos locales confirmado limpia y reabre la base', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prefs = InMemoryPreferencesStore();
    await prefs.setStringList('favorite_tool_ids', ['raffle']);
    final container = await pumpTestApp(
      tester,
      prefs: prefs,
      initialLocation: '/ajustes',
    );

    await tester.tap(find.text('Borrar datos locales'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar todo'));
    await tester.pump();
    await waitReal(
      tester,
      () async => await prefs.getStringList('favorite_tool_ids') == null,
    );
    await settleBootstrap(tester, container);

    expect(await prefs.getStringList('favorite_tool_ids'), isNull);
    expect(find.text('Datos locales eliminados'), findsOneWidget);
    expect(find.text('Ajustes'), findsWidgets);
  });

  testWidgets('abre créditos', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpTestApp(tester, initialLocation: '/ajustes');
    await tester.tap(find.text('Créditos'));
    await tester.pumpAndSettle();
    expect(find.text('Luis Fernando Mayta Campos'), findsOneWidget);
  });

  testWidgets('muestra el enlace a la política de privacidad', (tester) async {
    await pumpTestApp(tester, initialLocation: '/ajustes');
    expect(find.text('Política de privacidad'), findsOneWidget);
    expect(find.text('Exportar todo a Excel'), findsOneWidget);
  });
}
