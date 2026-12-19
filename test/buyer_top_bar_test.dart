import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sistema_rocha/core/services/session_service.dart';
import 'package:sistema_rocha/features/buyer/widgets/buyer_top_bar.dart';

void main() {
  testWidgets('o botão Admin só aparece para administradores', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 900);
    addTearDown(tester.view.reset);
    final session = SessionService.instance..clear();
    addTearDown(session.clear);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: BuyerTopBar())));
    expect(find.text('Admin'), findsNothing);

    session.updateLocalUser({'uid': 'u1', 'name': 'Ana', 'role': 'buyer'});
    await tester.pump();
    expect(find.text('Olá, Ana'), findsOneWidget);
    expect(find.text('Admin'), findsNothing);

    session.updateLocalUser({'role': 'admin'});
    await tester.pump();
    expect(find.text('Admin'), findsOneWidget);

    session.clear();
    await tester.pump();
    expect(find.text('Admin'), findsNothing);
  });
}
