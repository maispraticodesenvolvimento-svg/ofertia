import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sistema_rocha/core/services/api_client.dart';
import 'package:sistema_rocha/core/services/favorites_service.dart';
import 'package:sistema_rocha/core/services/session_service.dart';
import 'package:sistema_rocha/core/widgets/favorite_button.dart';
import 'package:sistema_rocha/features/admin/screens/admin_search_screen.dart';
import 'package:sistema_rocha/features/admin/screens/admin_withdrawals_screen.dart';
import 'package:sistema_rocha/features/buyer/screens/order_screen.dart';

http.Response json(Object body, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

void main() {
  late List<String> requests;
  late Map<String, dynamic> order;
  var role = 'buyer';
  var mode = 'mock';

  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    Future<void> load(String family, String file) async {
      final bytes = File('$fonts/$file').readAsBytesSync();
      await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }

    for (final weight in ['regular', '500']) {
      await load('Inter_$weight', 'roboto-regular.ttf');
    }
    for (final weight in ['600', '700', '800']) {
      await load('Inter_$weight', 'roboto-bold.ttf');
    }
    await load('MaterialIcons', 'materialicons-regular.otf');
  });

  setUp(() {
    requests = [];
    role = 'buyer';
    mode = 'mock';
    order = {
      'id': 'a1',
      'status': 'pending',
      'total': 120,
      'createdAt': DateTime(2026, 1, 2, 10).millisecondsSinceEpoch,
      'expiresAt': DateTime(2026, 1, 2, 10, 40).millisecondsSinceEpoch,
      'items': [
        {'productId': 'p1', 'name': 'Geladeira', 'unitPrice': 100, 'quantity': 1},
      ],
      'shipping': {'company': 'Correios', 'serviceName': 'PAC', 'shippingPrice': 20, 'deliveryTime': 5},
      'payment': {'method': 'pix', 'status': 'pending'},
      'deliveryAddress': {'name': 'Ana', 'street': 'Rua A', 'number': '10', 'city': 'Nova Lima', 'state': 'MG'},
    };
  });

  final client = MockClient((request) async {
    requests.add('${request.method} ${request.url.path} ${request.body}'.trim());
    if (request.url.path.endsWith('/payment')) {
      final approved = request.body.contains('approved');
      order['status'] = approved ? 'paid' : 'pending';
      order['payment'] = {'method': 'pix', 'status': approved ? 'paid' : 'declined', 'provider': 'mock'};
      if (approved) order['paidAt'] = 1;
      return json({'mode': 'mock', 'url': null});
    }
    if (request.method == 'PATCH' && request.url.path.startsWith('/api/orders/')) {
      final body = jsonDecode(request.body) as Map;
      order['status'] = {'cancel': 'cancelled', 'ship': 'shipped', 'deliver': 'delivered'}[body['action']];
      if (body['trackingCode'] != null) order['trackingCode'] = body['trackingCode'];
    }
    return json({'item': order, 'role': role, 'paymentMode': mode});
  });

  Future<void> open(WidgetTester tester, Widget child, {Size size = const Size(1200, 900)}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await tester.pumpAndSettle();
  }

  Widget screen({bool admin = false}) => OrderScreen(orderId: 'a1', asAdmin: admin, api: ApiClient(client: client));

  for (final size in const [Size(360, 740), Size(1200, 900)]) {
    testWidgets('comprador simula recusa e depois aprovação (${size.width.toInt()})', (tester) async {
      await open(tester, screen(), size: size);
      expect(find.text('Aguardando pagamento'), findsOneWidget);
      expect(find.textContaining('nada será cobrado'), findsOneWidget);

      await tester.ensureVisible(find.text('Simular pagamento recusado'));
      await tester.tap(find.text('Simular pagamento recusado'));
      await tester.pumpAndSettle();
      expect(find.text('Pagamento recusado'), findsOneWidget);

      await tester.ensureVisible(find.text('Simular pagamento aprovado'));
      await tester.tap(find.text('Simular pagamento aprovado'));
      await tester.pumpAndSettle();
      expect(find.text('Simular pagamento aprovado'), findsNothing);
      expect(find.text('Cancelar pedido'), findsNothing);
      expect(find.textContaining('nenhum valor foi cobrado'), findsOneWidget);
      expect(requests, contains('POST /api/orders/a1/payment {"simulate":"approved"}'));
    });
  }

  testWidgets('com a Stripe ligada não há simulação', (tester) async {
    mode = 'stripe';
    await open(tester, screen());
    expect(find.text('Pagar com Pix'), findsOneWidget);
    expect(find.textContaining('Simular'), findsNothing);
  });

  testWidgets('comprador cancela após confirmar', (tester) async {
    await open(tester, screen());
    await tester.tap(find.text('Cancelar pedido'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cancelar pedido'));
    await tester.pumpAndSettle();
    expect(find.text('Cancelado'), findsOneWidget);
    expect(requests, contains('PATCH /api/orders/a1 {"action":"cancel"}'));
  });

  testWidgets('vendedor informa o envio com rastreio', (tester) async {
    role = 'seller';
    order.addAll({'status': 'paid', 'paidAt': 1, 'platformFee': 10, 'sellerNet': 90});
    await open(tester, screen());
    expect(find.textContaining('Rua A, 10'), findsOneWidget);
    expect(find.textContaining('estornar'), findsNothing);
    await tester.tap(find.text('Informar envio'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'BR123');
    await tester.tap(find.text('Confirmar envio'));
    await tester.pumpAndSettle();
    expect(find.text('Rastreio: BR123'), findsOneWidget);
    expect(find.text('Confirmar entrega'), findsNothing);
  });

  testWidgets('admin estorna identificando-se como admin', (tester) async {
    order.addAll({'status': 'paid', 'paidAt': 1});
    await open(tester, screen(admin: true));
    await tester.tap(find.text('Cancelar e estornar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Estornar'));
    await tester.pumpAndSettle();
    expect(requests, contains('PATCH /api/orders/a1 {"action":"cancel","asAdmin":true}'));
  });

  testWidgets('volta da Stripe confere até o pagamento aparecer', (tester) async {
    mode = 'stripe';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: OrderScreen(orderId: 'a1', returnedFromPayment: true, api: ApiClient(client: client))),
    ));
    await tester.pump();
    await tester.pump();
    order.addAll({'status': 'paid', 'paidAt': 1});
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Pagar com Pix'), findsNothing);
    expect(requests.length, 2);
  });

  testWidgets('favorito muda na hora, persiste e volta atrás se falhar', (tester) async {
    var fail = false;
    FavoritesService.instance = FavoritesService(
      api: ApiClient(client: MockClient((request) async {
        requests.add('${request.method} ${request.url.path}');
        if (fail) return json({'error': 'fora do ar'}, 500);
        return request.method == 'GET' ? json({'ids': ['p1']}) : json({'ok': true});
      })),
    );
    SessionService.instance.updateLocalUser({'uid': 'u1'});
    addTearDown(SessionService.instance.clear);
    await open(tester, const Row(children: [FavoriteButton(productId: 'p1'), FavoriteButton(productId: 'p2')]));
    expect(find.byIcon(Icons.favorite), findsOneWidget);

    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite), findsNWidgets(2));
    expect(requests.last, 'PUT /api/user/favorites');

    fail = true;
    await tester.tap(find.byIcon(Icons.favorite).first);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite), findsNWidgets(2));
  });

  testWidgets('admin confirma o saque pago', (tester) async {
    var status = 'pending';
    final api = ApiClient(client: MockClient((request) async {
      if (request.method == 'PATCH') status = (jsonDecode(request.body) as Map)['status'] as String;
      return json({
        'items': [
          {'id': 'w1', 'userId': 'u1', 'amount': 50, 'pixKey': 'chave', 'pixType': 'CPF', 'status': status},
        ],
      });
    }));
    await open(tester, AdminWithdrawalsScreen(api: api));
    await tester.tap(find.text('Marcar como pago'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Já fiz o Pix'));
    await tester.pumpAndSettle();
    expect(find.text('Pago'), findsOneWidget);
  });

  testWidgets('reclamação aberta após a lista carregar impede o Pix', (tester) async {
    var blocked = false;
    final api = ApiClient(client: MockClient((request) async => json({
          'items': [
            {'id': 'w1', 'userId': 'u1', 'amount': 50, 'pixKey': 'k', 'pixType': 'CPF', 'status': 'pending', 'blocked': blocked},
          ],
        })));
    await open(tester, AdminWithdrawalsScreen(api: api));
    expect(find.textContaining('não faça o Pix'), findsNothing);
    blocked = true;
    await tester.tap(find.text('Marcar como pago'));
    await tester.pumpAndSettle();
    expect(find.text('Já fiz o Pix'), findsNothing);
    expect(find.textContaining('não faça o Pix'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
  });

  testWidgets('busca do admin encontra pedido e usuário e abre o pedido', (tester) async {
    final api = ApiClient(client: MockClient((request) async => json({
          'items': switch (request.url.path) {
            '/api/orders' => [order, {...order, 'id': 'b2', 'items': <Object>[]}],
            '/api/users' => [{'uid': 'u1', 'name': 'Gelson', 'email': 'g@x'}, {'uid': 'u2', 'name': 'Bia'}],
            _ => <Object>[],
          },
        })));
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => Scaffold(body: AdminSearchScreen(query: 'GEL', api: api))),
      GoRoute(path: '/admin/orders/:id', builder: (_, state) => Text('abriu ${state.pathParameters['id']}')),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('Gelson'), findsOneWidget);
    expect(find.text('Bia'), findsNothing);
    expect(find.text('Nada encontrado.'), findsOneWidget);
    await tester.tap(find.text('Geladeira'));
    await tester.pumpAndSettle();
    expect(find.text('abriu a1'), findsOneWidget);
  });
}
