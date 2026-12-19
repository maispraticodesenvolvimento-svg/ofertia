import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sistema_rocha/core/services/api_client.dart';
import 'package:sistema_rocha/core/widgets/product_image.dart';
import 'package:sistema_rocha/features/buyer/widgets/notifications_panel.dart';

const _pixel = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

void main() {
  testWidgets('mostra a foto do produto e o clique leva à compra', (tester) async {
    final api = ApiClient(client: MockClient((request) async => http.Response(
          jsonEncode(request.url.queryParameters['images'] == 'true'
              ? {'products': {'n1': 'p1'}, 'images': {'p1': _pixel}}
              : {
                  'items': [
                    {'id': 'n1', 'title': 'Sua oferta foi aceita!', 'body': 'Geladeira', 'read': true, 'link': '/buyer/checkout/offer/p1/b1'},
                    {'id': 'n2', 'title': 'Saque aprovado', 'body': 'Valor enviado', 'read': true},
                  ],
                }),
          200,
          headers: {'content-type': 'application/json'},
        )));
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => TextButton(
          onPressed: () => showDialog<void>(context: context, builder: (_) => NotificationsPanel(api: api)),
          child: const Text('abrir'),
        ),
      ),
      GoRoute(path: '/buyer/checkout/offer/:p/:o', builder: (_, state) => Text('compra ${state.pathParameters['o']}')),
    ]);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductImage), findsOneWidget);
    expect(find.descendant(of: find.widgetWithText(ListTile, 'Saque aprovado'), matching: find.byIcon(Icons.notifications_none)), findsOneWidget);
    await tester.tap(find.text('Sua oferta foi aceita!'));
    await tester.pumpAndSettle();
    expect(find.text('compra b1'), findsOneWidget);
  });
}
