import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sistema_rocha/core/router/app_router.dart';
import 'package:sistema_rocha/core/services/api_client.dart';
import 'package:sistema_rocha/features/buyer/screens/buyer_offers_screen.dart';
import 'package:sistema_rocha/features/buyer/widgets/buyer_mobile_bottom_bar.dart';

void main() {
  test('sem produto, a página de ofertas volta ao catálogo', () {
    expect(offersRedirect(Uri.parse('/buyer/offers')), '/buyer/products');
    expect(offersRedirect(Uri.parse('/buyer/offers?type=buy&productId=')), '/buyer/products');
    expect(offersRedirect(Uri.parse('/buyer/offers?type=buy&productId=p1')), isNull);
  });

  testWidgets('mostra só as ofertas do produto, mantém o produto ao trocar de aba e volta a ele', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1200);
    addTearDown(tester.view.reset);
    final api = ApiClient(client: MockClient((request) async => http.Response(
          jsonEncode(request.url.path == '/api/products/p1'
              ? {'item': {'id': 'p1', 'name': 'Geladeira'}}
              : {
                  'items': [
                    {'id': 'a', 'productId': 'p1', 'productName': 'Geladeira', 'userName': 'Sara', 'price': 10},
                    {'id': 'b', 'productId': 'p2', 'productName': 'Outro', 'userName': 'Caio', 'price': 20},
                  ],
                }),
          200,
          headers: {'content-type': 'application/json'},
        )));
    late Uri current;
    final router = GoRouter(initialLocation: '/buyer/offers?productId=p1', routes: [
      GoRoute(
        path: '/buyer/offers',
        pageBuilder: (_, state) {
          current = state.uri;
          return NoTransitionPage(
            child: Scaffold(body: BuyerOffersScreen(productId: state.uri.queryParameters['productId']!, api: api)),
          );
        },
      ),
      GoRoute(path: '/buyer/product/:id', builder: (_, state) => Text('produto ${state.pathParameters['id']}')),
    ]);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('Sara'), findsOneWidget);
    expect(find.text('Caio'), findsNothing);
    await tester.tap(find.text('Ofertas de Compra'));
    await tester.pumpAndSettle();
    expect(current.queryParameters, {'type': 'buy', 'productId': 'p1'});
    await tester.tap(find.text('Voltar ao produto'));
    await tester.pumpAndSettle();
    expect(find.text('produto p1'), findsOneWidget);
  });

  testWidgets('barra do celular não leva às ofertas e Perfil abre a conta', (tester) async {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(bottomNavigationBar: BuyerMobileBottomBar())),
      GoRoute(path: '/buyer/account', builder: (_, _) => const Text('conta')),
    ]);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    expect(find.text('Ofertas'), findsNothing);
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(find.text('conta'), findsOneWidget);
  });
}
