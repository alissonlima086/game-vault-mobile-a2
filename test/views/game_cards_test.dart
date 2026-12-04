import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_a2/models/game.dart';
import 'package:mobile_a2/views/widgets/game_cards.dart';

Widget _card(TargetPlatform platform) => MaterialApp(
  theme: ThemeData(platform: platform),
  home: const Scaffold(
    body: Center(
      child: SizedBox(
        width: 200,
        height: 300,
        child: GamePosterCard(
          game: Game(id: 1, name: 'EA Sports FC 27'),
          subtitle: '25/09/2026',
          width: double.infinity,
          revealOnHover: true,
        ),
      ),
    ),
  ),
);

double _overlayOpacity(WidgetTester tester) =>
    tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;

void main() {
  testWidgets('desktop: capa limpa e escurece com título ao passar o mouse', (
    tester,
  ) async {
    await tester.pumpWidget(_card(TargetPlatform.linux));
    expect(_overlayOpacity(tester), 0);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(GamePosterCard)));
    await tester.pumpAndSettle();

    expect(_overlayOpacity(tester), 1);
    expect(find.text('EA Sports FC 27'), findsOneWidget);
    expect(find.text('25/09/2026'), findsOneWidget);

    await mouse.moveTo(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(_overlayOpacity(tester), 0);
  });

  testWidgets('celular: título continua visível, sem camada de hover', (
    tester,
  ) async {
    await tester.pumpWidget(_card(TargetPlatform.android));
    expect(find.byType(AnimatedOpacity), findsNothing);
    expect(find.text('EA Sports FC 27'), findsOneWidget);
  });
}
