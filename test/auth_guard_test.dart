import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sistema_rocha/core/services/session_service.dart';
import 'package:sistema_rocha/core/widgets/auth_guard.dart';

/// Mantém a conferência da sessão pendente: o teste controla sozinho quem está logado.
class _PendingHttpClient implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) => Completer<HttpClientRequest>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _PendingHttp extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _PendingHttpClient();
}

int _mounts = 0;

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  @override
  void initState() {
    super.initState();
    _mounts++;
  }

  @override
  Widget build(BuildContext context) => const Text('página');
}

void main() {
  const app = MaterialApp(home: AuthGuard(placeholder: Text('estrutura vazia'), child: _Page()));

  setUp(() {
    HttpOverrides.global = _PendingHttp();
    _mounts = 0;
    SessionService.instance.clear();
  });

  testWidgets('sem sessão conhecida mostra a estrutura enquanto confere', (tester) async {
    await tester.pumpWidget(app);
    expect(find.text('estrutura vazia'), findsOneWidget);
    expect(find.text('página'), findsNothing);
  });

  testWidgets('com sessão abre na hora e só recria a página se o usuário mudar', (tester) async {
    final session = SessionService.instance;
    session.updateLocalUser({'uid': 'u1'});
    await tester.pumpWidget(app);
    expect(find.text('página'), findsOneWidget);

    session.updateLocalUser({'uid': 'u1', 'name': 'Ana'});
    await tester.pump();
    await tester.pump();
    expect(_mounts, 1);

    session.updateLocalUser({'uid': 'u2'});
    await tester.pump();
    await tester.pump();
    expect(_mounts, 2);

    session.clear();
    await tester.pump();
    await tester.pump();
    expect(find.text('página'), findsNothing);
  });
}
