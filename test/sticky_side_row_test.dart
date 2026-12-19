import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sistema_rocha/core/widgets/sticky_side_row.dart';

void main() {
  testWidgets('a lateral acompanha a rolagem, continua clicável e para no fim do card', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.reset);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var taps = 0;
    Widget page(double contentHeight) => MaterialApp(
          home: ListView(controller: scroll, children: [
            const SizedBox(height: 100),
            StickySideRow(
              sideWidth: 200,
              gap: 20,
              topInset: 16,
              side: GestureDetector(
                key: const Key('side'),
                onTap: () => taps++,
                child: Container(height: 300, color: Colors.red),
              ),
              content: SizedBox(key: const Key('content'), height: contentHeight),
            ),
            const SizedBox(height: 2000),
          ]),
        );
    double top() => tester.getTopLeft(find.byKey(const Key('side'))).dy;
    Future<void> scrollTo(double value) async {
      scroll.jumpTo(value);
      await tester.pump();
    }

    await tester.pumpWidget(page(1000));
    expect(top(), 100);
    expect(tester.getSize(find.byKey(const Key('content'))).width, 580);
    await scrollTo(50);
    expect(top(), 50);
    await scrollTo(400);
    expect(top(), 16);
    await tester.tap(find.byKey(const Key('side')));
    expect(taps, 1);
    // Fim do card: 100 + 1000 - 300 = 800.
    await scrollTo(900);
    expect(top(), -100);
    // Card mais alto: a lateral volta a acompanhar.
    await tester.pumpWidget(page(1500));
    await tester.pump();
    expect(top(), 16);
    await scrollTo(0);
    expect(top(), 100);
    // Lateral mais alta que o conteúdo: não se move.
    await tester.pumpWidget(page(200));
    await scrollTo(150);
    expect(top(), -50);
  });
}
