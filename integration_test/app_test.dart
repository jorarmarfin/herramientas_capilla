// Ejecutar con dispositivo/emulador en modo avión (SPEC G01):
//   flutter test integration_test
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:herramientas_capilla/app/main_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/app/app.dart';
import 'package:herramientas_capilla/app/tool_registry.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('arranca offline y abre cada herramienta del catálogo', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: const HerramientasCapillaApp(),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.byType(AppBottomNav), findsOneWidget);

    for (final tool in toolRegistry) {
      final scrollable = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text(tool.title),
        200,
        scrollable: scrollable,
      );
      await tester.tap(find.text(tool.title));
      await tester.pumpAndSettle();
      expect(find.byType(BackButton), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }
  });
}
