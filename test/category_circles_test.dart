import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sistema_rocha/features/buyer/widgets/category_circles.dart';

void main() {
  testWidgets('tocar na categoria abre os produtos dela', (tester) async {
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(
          body: CategoryCircles(categories: [
            {'name': 'Casa e Decoração', 'icon': 'chair'},
            {'name': 'Tecnologia', 'icon': 'desconhecido'},
          ]),
        ),
      ),
      GoRoute(path: '/buyer/products', builder: (_, state) => Text('lista ${state.uri.queryParameters['category']}')),
    ]);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    expect(find.byIcon(Icons.category_outlined), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chair_outlined));
    await tester.pumpAndSettle();
    expect(find.text('lista Casa e Decoração'), findsOneWidget);
  });
}
