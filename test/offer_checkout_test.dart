import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sistema_rocha/core/services/api_client.dart';
import 'package:sistema_rocha/features/buyer/screens/buyer_checkout_confirmation_screen.dart';
import 'package:sistema_rocha/features/buyer/screens/offer_checkout_screen.dart';

void main() {
  Future<void> open(WidgetTester tester, {List offers = const [], List orders = const [], bool Function()? fail}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1600);
    addTearDown(tester.view.reset);
    final api = ApiClient(client: MockClient((request) async {
      final path = request.url.path;
      final failed = fail?.call() ?? false;
      final body = failed
          ? {'error': 'Servidor fora do ar'}
          : switch (path) {
              '/api/products/p1/offers' => {'sellOffers': offers, 'buyOffers': []},
              '/api/products/p1' => {'item': {'id': 'p1', 'name': 'Geladeira', 'category': 'Casa', 'description': '', 'status': 'active'}},
              '/api/orders' => {'items': orders},
              '/api/payment-methods' => {'items': [{'id': 'pix', 'name': 'Pix', 'subtitle': ''}]},
              '/api/shipping/quote' => {'items': []},
              _ => {'items': [], 'item': {'uid': 'buyer', 'name': 'Ana'}},
            };
      return http.Response.bytes(utf8.encode(jsonEncode(body)), failed ? 500 : 200, headers: {'content-type': 'application/json'});
    }));
    final router = GoRouter(initialLocation: '/buyer/checkout/offer/p1/b1', routes: [
      GoRoute(
        path: '/buyer/checkout/offer/:p/:o',
        builder: (_, state) => OfferCheckoutScreen(productId: state.pathParameters['p']!, buyOfferId: state.pathParameters['o']!, api: api),
      ),
      GoRoute(path: '/buyer/order/:id', builder: (_, state) => Text('pedido ${state.pathParameters['id']}')),
      GoRoute(path: '/buyer/product/:id', builder: (_, state) => Text('produto ${state.pathParameters['id']}')),
    ]);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  }

  final reserved = {'id': 's9', 'buyOfferId': 'b1', 'exclusiveTo': 'buyer', 'userName': 'Sara', 'price': 80};

  testWidgets('abre a compra da oferta aceita e voltar leva ao produto', (tester) async {
    await open(tester, offers: [{'id': 's1', 'price': 10}, reserved]);
    final screen = tester.widget<BuyerCheckoutConfirmationScreen>(find.byType(BuyerCheckoutConfirmationScreen));
    expect(screen.offer['id'], 's9');
    double cardTop(String title) => tester
        .getTopLeft(find.ancestor(of: find.textContaining(title), matching: find.byType(Container)).first)
        .dy;
    expect(cardTop('Resumo do Pedido'), cardTop('Seus Dados Pessoais'));
    await tester.tap(find.text('Voltar ao produto'));
    await tester.pumpAndSettle();
    expect(find.text('produto p1'), findsOneWidget);
  });

  testWidgets('pedido já criado abre o pedido, ignorando os cancelados', (tester) async {
    await open(tester, orders: [
      {'id': 'o1', 'buyOfferId': 'b1', 'status': 'cancelled'},
      {'id': 'o2', 'buyOfferId': 'b1', 'status': 'pending'},
    ]);
    expect(find.text('pedido o2'), findsOneWidget);
  });

  testWidgets('compra indisponível explica o motivo', (tester) async {
    await open(tester, offers: [{'id': 's1', 'price': 10}]);
    expect(find.textContaining('não está mais disponível'), findsOneWidget);
    await tester.tap(find.text('Ver produto'));
    await tester.pumpAndSettle();
    expect(find.text('produto p1'), findsOneWidget);
  });

  testWidgets('falha de rede permite tentar de novo', (tester) async {
    var down = true;
    await open(tester, offers: [reserved], fail: () => down);
    down = false;
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.byType(BuyerCheckoutConfirmationScreen), findsOneWidget);
  });
}
