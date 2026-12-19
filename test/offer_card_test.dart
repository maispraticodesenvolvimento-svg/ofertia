import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sistema_rocha/features/buyer/widgets/offer_card.dart';

void main() {
  testWidgets('o card inteiro é clicável e o botão interno não dispara o card', (tester) async {
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var card = 0, retry = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: OfferCard(
          userName: 'Vendedor com um nome muito comprido para caber na linha',
          price: 'R\$ 12.345,00',
          actionLabel: 'Comprar',
          note: 'Aceitou sua oferta',
          color: Colors.green,
          onTap: () => card++,
          details: TextButton(onPressed: () => retry++, child: const Text('Tentar novamente')),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    final box = tester.getRect(find.byType(InkWell).first);
    await tester.tapAt(box.topLeft + const Offset(12, 12));
    await tester.tapAt(box.bottomRight - const Offset(12, 12));
    await tester.tap(find.text('Comprar'));
    expect(card, 3);
    await tester.tap(find.text('Tentar novamente'));
    expect(retry, 1);
    expect(card, 3);
  });
}
