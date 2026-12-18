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
import 'package:sistema_rocha/core/services/session_service.dart';
import 'package:sistema_rocha/features/buyer/screens/buyer_user_hub_screen.dart';
import 'package:sistema_rocha/features/buyer/widgets/account_desktop_shell.dart';

void main() {
  late List<String> requests;

  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    // A fonte padrão dos testes é bem mais larga que a Inter e acusa estouros irreais.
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
  setUp(() => requests = []);

  ApiClient api({bool fail = false}) => ApiClient(
        client: MockClient((request) async {
          final path = request.url.hasQuery ? '${request.url.path}?${request.url.query}' : request.url.path;
          requests.add(path);
          await Future<void>.delayed(const Duration(milliseconds: 50));
          if (fail) return http.Response('{"error":"fora do ar"}', 500);
          final now = DateTime.now().millisecondsSinceEpoch;
          final body = switch (path) {
            '/api/orders' => {
                'items': [
                  {
                    'id': 'a1',
                    'status': 'pending',
                    'total': 3500,
                    'createdAt': now,
                    'items': [
                      {'productId': 'p1', 'name': 'Geladeira', 'unitPrice': 3500, 'quantity': 1},
                    ],
                  },
                  {
                    'id': 'a2',
                    'status': 'paid',
                    'total': 90,
                    'createdAt': now - const Duration(days: 200).inMilliseconds,
                    'items': [
                      {'productId': 'p2', 'name': 'Cafeteira', 'unitPrice': 90, 'quantity': 1},
                    ],
                  },
                ],
              },
            '/api/orders?products=true' => {
                'products': {
                  'p1': {'category': 'Eletro', 'image': null},
                  'p2': {'category': 'Cozinha', 'image': null},
                },
              },
            '/api/orders?sales=true' => {
                'items': [
                  {
                    'id': 'v1',
                    'status': 'paid',
                    'paidAt': now,
                    'total': 30,
                    'createdAt': now,
                    'items': [
                      {'productId': 'p3', 'name': 'Mesa', 'unitPrice': 10, 'quantity': 1},
                    ],
                  },
                  {'id': 'v2', 'status': 'cancelled', 'total': 5, 'createdAt': now, 'items': [{'name': 'Vencida'}]},
                ],
              },
            '/api/user/favorites' => {
                'items': [
                  {'id': 'p9', 'name': 'Violão', 'category': 'Música', 'price': 700, 'available': false, 'favoritedAt': now},
                ],
              },
            '/api/user/offers' => {
                'items': [
                  {'id': 'o1', 'type': 'sell', 'status': 'sold', 'productName': 'Mesa', 'price': 10, 'createdAt': now},
                  {'id': 'o2', 'type': 'buy', 'status': 'active', 'productName': 'Sofá', 'price': 20, 'createdAt': now},
                ],
              },
            _ => {
                'finance': {'availableBalance': 12, 'totalSold': 12, 'salesCount': 1, 'activeOffersCount': 1},
                'withdrawals': <Object>[],
              },
          };
          return http.Response.bytes(utf8.encode(jsonEncode(body)), 200, headers: {'content-type': 'application/json'});
        }),
      );

  Future<void> open(WidgetTester tester, Size size, {int? tab, bool fail = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => BuyerUserHubScreen(initialTab: tab, api: api(fail: fail))),
        GoRoute(path: '/buyer/order/:id', builder: (_, state) => Text('pedido ${state.pathParameters['id']}')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  }

  const desktop = Size(1280, 800);

  testWidgets('abre vazia e só então busca os dados da seção aberta', (tester) async {
    await open(tester, desktop, tab: 1);
    expect(find.text('Minhas compras'), findsOneWidget);
    expect(find.byType(AccountSkeleton), findsOneWidget);
    expect(find.text('Geladeira'), findsNothing);

    await tester.pumpAndSettle();
    expect(find.text('Geladeira'), findsOneWidget);
    // O pedido pendente oferece o pagamento; o pago, uma nova compra.
    expect(find.text('Pagar agora'), findsOneWidget);
    expect(find.text('Comprar novamente'), findsOneWidget);
    expect(requests, ['/api/orders', '/api/orders?products=true']);
  });

  testWidgets('busca, data e categoria filtram as compras', (tester) async {
    await open(tester, desktop, tab: 1);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'cafe');
    await tester.pump();
    expect(find.text('Geladeira'), findsNothing);
    expect(find.text('Cafeteira'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');

    await tester.tap(find.text('Data da compra'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Últimos 30 dias'));
    await tester.pumpAndSettle();
    expect(find.text('Geladeira'), findsOneWidget);
    expect(find.text('Cafeteira'), findsNothing);

    await tester.tap(find.text('Categorias'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cozinha'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nenhum resultado'), findsOneWidget);
  });

  testWidgets('barra lateral navega, expande e não repete buscas', (tester) async {
    await open(tester, const Size(961, 700));
    await tester.pumpAndSettle();
    expect(find.text('Saldo Disponível'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    for (final (label, title) in [
      ('Compras', 'Minhas compras'),
      ('Vendas', 'Minhas vendas'),
      ('Favoritos', 'Violão'),
      ('Minhas ofertas', 'Busque por oferta...'),
      ('Faturamento', 'Histórico de Saques'),
      ('Meu perfil', 'Saldo Disponível'),
    ]) {
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      if (label == 'Vendas') {
        expect(find.text('Mesa'), findsOneWidget);
        expect(find.text('Vencida'), findsNothing);
      }
    }
    expect(requests, [
      '/api/user/finance',
      '/api/orders',
      '/api/orders?products=true',
      '/api/orders?sales=true',
      '/api/orders?sales=true&products=true',
      '/api/user/favorites',
      '/api/user/offers',
    ]);
  });

  testWidgets('ver detalhe abre a página do pedido', (tester) async {
    await open(tester, desktop, tab: 1);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver detalhe').first);
    await tester.pumpAndSettle();
    expect(find.text('pedido a1'), findsOneWidget);
  });

  testWidgets('erro oferece nova tentativa em vez de lista vazia', (tester) async {
    await open(tester, desktop, tab: 1, fail: true);
    await tester.pumpAndSettle();
    expect(find.textContaining('fora do ar'), findsOneWidget);
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(requests, ['/api/orders', '/api/orders']);
  });

  testWidgets('celular mantém as abas superiores', (tester) async {
    await open(tester, const Size(400, 800));
    await tester.pumpAndSettle();
    expect(find.byType(AccountDesktopShell), findsNothing);
    await tester.tap(find.text('Compras'));
    await tester.pumpAndSettle();
    expect(find.text('Geladeira'), findsOneWidget);
    expect(find.text('Pagar agora'), findsOneWidget);
    await tester.tap(find.text('Favoritos'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Indisponível'), findsOneWidget);
    expect(requests, ['/api/user/finance', '/api/orders', '/api/user/favorites']);
  });

  testWidgets('perfil mostra os dados do usuário e permite atualizar', (tester) async {
    SessionService.instance.updateLocalUser({
      'uid': 'u1',
      'name': 'Ana Souza',
      'email': 'ana@example.com',
      'phone': '31 99999-0000',
      'document': '000.000.000-00',
      'address': {'cep': '30000-000', 'street': 'Rua A', 'number': '10', 'city': 'Nova Lima', 'state': 'MG'},
    });
    addTearDown(SessionService.instance.clear);
    // Mesmo com o financeiro fora do ar, os dados continuam visíveis.
    await open(tester, const Size(961, 700), fail: true);
    await tester.pumpAndSettle();
    expect(find.text('ana@example.com'), findsOneWidget);
    expect(find.text('Rua A, 10'), findsOneWidget);
    expect(find.text('Nova Lima - MG'), findsOneWidget);
    expect(find.text('Não informado'), findsNWidgets(2)); // complemento e bairro

    SessionService.instance.updateLocalUser({'phone': '31 98888-0000'});
    await tester.pump();
    expect(find.text('31 98888-0000'), findsOneWidget);

    await tester.tap(find.text('Atualizar dados'));
    await tester.pumpAndSettle();
    expect(find.text('Editar dados e endereço'), findsOneWidget);
  });
}
