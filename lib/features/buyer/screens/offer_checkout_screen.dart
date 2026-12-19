import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/models/product.dart';
import '../../../core/services/api_client.dart';
import '../../../core/theme/app_theme.dart';
import 'buyer_checkout_confirmation_screen.dart';

/// Abre a compra reservada para quem teve a oferta de compra aceita.
/// Se o pedido já foi criado, leva direto a ele.
class OfferCheckoutScreen extends StatefulWidget {
  const OfferCheckoutScreen({super.key, required this.productId, required this.buyOfferId, this.api});

  final String productId;
  final String buyOfferId;
  final ApiClient? api;

  @override
  State<OfferCheckoutScreen> createState() => _OfferCheckoutScreenState();
}

class _OfferCheckoutScreenState extends State<OfferCheckoutScreen> {
  late final ApiClient _api = widget.api ?? ApiClient();
  Product? _product;
  Map<String, dynamic>? _offer;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final offers = (await _api.getProductOffers(widget.productId))['sellOffers'] ?? const [];
      final offer = offers.where((item) => item['buyOfferId'] == widget.buyOfferId).firstOrNull;
      if (offer != null) {
        final product = await _api.getProduct(widget.productId);
        if (!mounted) return;
        setState(() {
          _product = product;
          _offer = offer;
          _loading = false;
        });
        return;
      }
      // A oferta sai da lista quando o comprador cria o pedido.
      final order = (await _api.getOrders())
          .where((item) => item['buyOfferId'] == widget.buyOfferId && item['status'] != 'cancelled')
          .firstOrNull;
      if (!mounted) return;
      if (order != null) return context.go('/buyer/order/${order['id']}');
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _error = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final product = _product;
    final offer = _offer;
    if (product != null && offer != null) {
      return BuyerCheckoutConfirmationScreen(product: product, offer: offer, api: widget.api);
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: _loading
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(_error == null ? Icons.remove_shopping_cart_outlined : Icons.cloud_off_outlined,
                      size: 44, color: AppColors.grey400),
                  const SizedBox(height: 12),
                  Text(
                    _error ??
                        'Esta compra não está mais disponível. O vendedor pode ter cancelado, '
                            'ou a oferta foi feita com outra conta.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(fontSize: 14, color: AppColors.grey700),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _error == null ? () => context.go('/buyer/product/${widget.productId}') : _retry,
                    child: Text(_error == null ? 'Ver produto' : 'Tentar novamente'),
                  ),
                ]),
              ),
      ),
    );
  }
}
