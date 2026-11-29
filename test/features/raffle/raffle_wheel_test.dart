import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/features/raffle/presentation/widgets/raffle_wheel.dart';

void main() {
  const names = ['Ana', 'Beto', 'Carla', 'Diego', 'Elena', 'Fito', 'Gaby'];

  Future<GlobalKey<RaffleWheelState>> pumpWheel(
    WidgetTester tester, {
    bool disableAnimations = false,
  }) async {
    final key = GlobalKey<RaffleWheelState>();
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: disableAnimations),
          child: Scaffold(
            body: SingleChildScrollView(
              child: RaffleWheel(key: key, names: names),
            ),
          ),
        ),
      ),
    );
    return key;
  }

  testWidgets('la ruleta frena siempre en el participante elegido', (
    tester,
  ) async {
    final key = await pumpWheel(tester);
    expect(find.text('¡Toca la ruleta para sortear!'), findsOneWidget);
    for (final target in [3, 0, 6, 6, 2]) {
      final done = key.currentState!.spinTo(target);
      await tester.pump(const Duration(milliseconds: 500));
      expect(key.currentState!.isSpinning, isTrue);
      await tester.pumpAndSettle();
      await done;
      expect(key.currentState!.isSpinning, isFalse);
      expect(find.text(names[target]), findsOneWidget);
    }
  });

  testWidgets('sin animaciones salta directo al resultado', (tester) async {
    final key = await pumpWheel(tester, disableAnimations: true);
    await key.currentState!.spinTo(4, animate: false);
    await tester.pump();
    expect(key.currentState!.isSpinning, isFalse);
    expect(find.text('Elena'), findsOneWidget);
  });
}
