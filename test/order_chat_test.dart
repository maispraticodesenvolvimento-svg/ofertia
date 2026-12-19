import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sistema_rocha/core/services/api_client.dart';
import 'package:sistema_rocha/core/widgets/reputation.dart';
import 'package:sistema_rocha/features/buyer/screens/order_screen.dart';
import 'package:sistema_rocha/features/buyer/widgets/offer_card.dart';

void main() {
  late List<String> requests;
  late Map<String, dynamic> order;
  late List<Map<String, dynamic>> messages;
  Map<String, dynamic>? rating;
  var role = 'buyer';
  var failSend = false;

  http.Response json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

  setUpAll(() => initializeDateFormatting('pt_BR'));

  setUp(() {
    requests = [];
    role = 'buyer';
    failSend = false;
    rating = null;
    messages = [
      {'id': 'm1', 'from': 'seller', 'kind': 'text', 'text': 'Vou postar amanhã', 'createdAt': 1000},
    ];
    order = {
      'id': 'a1',
      'status': 'paid',
      'sellerUid': 's1',
      'total': 120,
      'paidAt': 1,
      'items': [
        {'productId': 'p1', 'name': 'Geladeira', 'unitPrice': 100, 'quantity': 1},
      ],
    };
  });

  final client = MockClient((request) async {
    final path = request.url.path;
    if (request.method != 'GET') requests.add('${request.method} $path ${request.body}');
    final body = request.body.isEmpty ? const {} : jsonDecode(request.body) as Map;
    if (path.endsWith('/messages')) {
      if (request.method == 'POST') {
        if (failSend) return json({'error': 'Sem conexão'}, 500);
        messages.add({'id': 'n${messages.length}', 'from': role, 'kind': 'text', 'text': body['text'], 'createdAt': 2000});
      }
      return json({'items': messages, 'role': role, 'status': order['status'], 'dispute': order['dispute']});
    }
    if (path.endsWith('/dispute')) {
      final opening = request.method == 'POST';
      order['dispute'] = {'status': opening ? 'open' : 'resolved', 'reason': body['reason'] ?? 'x'};
      return json({'dispute': order['dispute']});
    }
    if (path.endsWith('/rating')) {
      rating = {'stars': body['stars'], 'comment': body['comment']};
      return json({'item': rating});
    }
    return json({
      'item': order,
      'role': role,
      'paymentMode': 'mock',
      'counterpart': {
        'uid': role == 'buyer' ? 's1' : 'b1',
        'role': role == 'buyer' ? 'seller' : 'buyer',
        'reputation': {'average': 4.5, 'count': 12, if (role == 'buyer') 'sales': 30},
      },
      'myRating': rating,
    });
  });

  Future<void> open(WidgetTester tester, {Size size = const Size(1200, 900), bool chat = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: OrderScreen(orderId: 'a1', openChat: chat, api: ApiClient(client: client))),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  for (final size in const [Size(360, 740), Size(1200, 900)]) {
    testWidgets('comprador conversa, abre e encerra uma reclamação (${size.width.toInt()})', (tester) async {
      await open(tester, size: size);
      expect(find.text('Vou postar amanhã'), findsOneWidget);
      expect(find.text('4,5 (12) • 30 vendas'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('chat-input')), 'Obrigado!');
      await tap(tester, find.byTooltip('Enviar mensagem'));
      expect(find.text('Obrigado!'), findsOneWidget);
      expect(requests, ['POST /api/orders/a1/messages {"text":"Obrigado!"}']);

      await tap(tester, find.text('Abrir reclamação'));
      final submit = find.widgetWithText(FilledButton, 'Enviar reclamação');
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tap(tester, find.text('Produto com defeito'));
      await tester.enterText(find.byKey(const Key('dispute-description')), 'Chegou com a porta quebrada');
      await tester.pump();
      await tap(tester, submit);
      expect(requests.last,
          'POST /api/orders/a1/dispute {"reason":"Produto com defeito","description":"Chegou com a porta quebrada"}');
      expect(find.text('Reclamação aberta: Produto com defeito'), findsOneWidget);
      expect(find.textContaining('• Reclamação aberta'), findsOneWidget);
      expect(find.text('Abrir reclamação'), findsNothing);

      await tap(tester, find.text('Problema resolvido, encerrar'));
      await tap(tester, find.widgetWithText(FilledButton, 'Encerrar'));
      expect(requests.last, 'PATCH /api/orders/a1/dispute {}');
      expect(find.textContaining('• Reclamação aberta'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('vendedor vê a reclamação mas não abre nem encerra', (tester) async {
    role = 'seller';
    order['dispute'] = {'status': 'open', 'reason': 'Não recebi o produto'};
    await open(tester);
    expect(find.text('Reclamação aberta: Não recebi o produto'), findsOneWidget);
    expect(find.text('Problema resolvido, encerrar'), findsNothing);
    expect(find.text('Abrir reclamação'), findsNothing);
  });

  testWidgets('mensagem que falhou continua no campo', (tester) async {
    failSend = true;
    await open(tester);
    await tester.enterText(find.byKey(const Key('chat-input')), 'Oi');
    await tap(tester, find.byTooltip('Enviar mensagem'));
    expect(find.widgetWithText(TextField, 'Oi'), findsOneWidget);
    expect(find.text('Sem conexão'), findsOneWidget);
  });

  testWidgets('mensagem nova aparece sozinha e a notificação abre na conversa', (tester) async {
    await open(tester, size: const Size(360, 740), chat: true);
    expect(tester.getRect(find.byKey(const Key('chat-input'))).top, lessThan(740));
    messages.add({'id': 'm2', 'from': 'seller', 'kind': 'text', 'text': 'Postado', 'createdAt': 3000});
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text('Postado'), findsOneWidget);
  });

  testWidgets('pedido cancelado deixa a conversa só para leitura', (tester) async {
    order['status'] = 'cancelled';
    await open(tester);
    expect(find.text('Vou postar amanhã'), findsOneWidget);
    expect(find.byKey(const Key('chat-input')), findsNothing);
    expect(find.text('Abrir reclamação'), findsNothing);
  });

  for (final (who, label, pick, stars) in const [
    ('buyer', 'vendedor', '0 estrela', 0),
    ('seller', 'comprador', '4 de 5', 4),
  ]) {
    testWidgets('após a entrega o $who avalia o $label com $stars', (tester) async {
      role = who;
      order['status'] = 'delivered';
      await open(tester, size: const Size(360, 740));
      expect(find.text('Avalie o $label'), findsOneWidget);
      final submit = find.widgetWithText(FilledButton, 'Enviar avaliação');
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tap(tester, stars == 0 ? find.text(pick) : find.byTooltip(pick));
      await tap(tester, submit);
      expect(requests, ['POST /api/orders/a1/rating {"stars":$stars,"comment":""}']);
      expect(find.text('Sua avaliação do $label'), findsOneWidget);
      expect(tester.widget<StarsView>(find.byType(StarsView)).stars, stars);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('card de oferta mostra nota e total de vendas', (tester) async {
    Widget card(Map<String, dynamic> reputation) => MaterialApp(
          home: Scaffold(
            body: OfferCard(
              userName: 'Loja',
              price: 'R\$ 10,00',
              actionLabel: 'Comprar',
              color: Colors.green,
              onTap: () {},
              reputation: reputation,
            ),
          ),
        );
    await tester.pumpWidget(card({'average': null, 'count': 0, 'sales': 1}));
    expect(find.text('Sem avaliações • 1 venda'), findsOneWidget);
    await tester.pumpWidget(card({'average': 5, 'count': 2}));
    expect(find.text('5,0 (2)'), findsOneWidget);
  });
}
