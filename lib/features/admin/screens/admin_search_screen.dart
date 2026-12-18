import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/models/product.dart';
import '../../../core/services/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/order_format.dart';

/// Resultado da busca da barra superior: produtos, pedidos e usuários.
class AdminSearchScreen extends StatefulWidget {
  const AdminSearchScreen({super.key, required this.query, this.api});

  final String query;
  final ApiClient? api;

  @override
  State<AdminSearchScreen> createState() => _AdminSearchScreenState();
}

class _AdminSearchScreenState extends State<AdminSearchScreen> {
  late final ApiClient _api = widget.api ?? ApiClient();
  late final Future<List<Map<String, dynamic>>> _orders = _api.getOrders(all: true);
  late final Future<List<Map<String, dynamic>>> _users = _loadUsers();
  late Future<List<Product>> _products = _searchProducts();

  Future<List<Product>> _searchProducts() => _api.getProducts(all: true, query: widget.query);

  Future<List<Map<String, dynamic>>> _loadUsers() async {
    final groups = await Future.wait(['buyer', 'vendor', 'admin'].map((role) => _api.getUsers(role: role)));
    return {for (final user in groups.expand((group) => group)) user['uid']: user}.values.toList();
  }

  @override
  void didUpdateWidget(covariant AdminSearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) _products = _searchProducts();
  }

  bool _matches(Iterable<Object?> values) {
    final query = widget.query.trim().toLowerCase();
    return values.any((value) => value != null && '$value'.toLowerCase().contains(query));
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(24), children: [
        Text('Resultados para “${widget.query}”',
            style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.grey900)),
        _section<Product>('Produtos', _products, (_) => true, (product) => ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(product.name),
              subtitle: Text('${product.category} • ${formatMoney(product.price)}'),
              onTap: () => context.go('/admin/products/${product.id}/edit', extra: product),
            )),
        _section<Map<String, dynamic>>(
            'Pedidos',
            _orders,
            (order) => _matches([order['id'], orderTitle(order), order['customerEmail'], order['sellerName']]),
            (order) => ListTile(
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: Text(orderTitle(order)),
                  subtitle: Text('${orderStatusLabel(order)} • ${formatMoney(order['total'])} • #${order['id']}'),
                  onTap: () => context.go('/admin/orders/${order['id']}'),
                )),
        _section<Map<String, dynamic>>(
            'Usuários',
            _users,
            (user) => _matches([user['name'], user['email'], user['phone']]),
            (user) => ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(user['name']?.toString() ?? user['email']?.toString() ?? 'Usuário'),
                  subtitle: Text(user['email']?.toString() ?? ''),
                )),
      ]);

  Widget _section<T>(String title, Future<List<T>> future, bool Function(T) matches, Widget Function(T) tile) =>
      FutureBuilder<List<T>>(
        future: future,
        builder: (context, snapshot) {
          final items = (snapshot.data ?? const []).where(matches).take(20).toList();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 24),
            Text(title, style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (snapshot.connectionState != ConnectionState.done)
              const LinearProgressIndicator()
            else if (snapshot.hasError)
              Text('${snapshot.error}')
            else if (items.isEmpty)
              Text('Nada encontrado.', style: GoogleFonts.inter(color: AppColors.grey600))
            else
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: Column(children: items.map(tile).toList()),
              ),
          ]);
        },
      );
}
