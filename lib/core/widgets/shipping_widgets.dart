import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/shipping_session.dart';
import '../services/via_cep_service.dart';

class DestinationCepField extends StatefulWidget {
  const DestinationCepField({super.key, required this.session, required this.onConsult});
  final ShippingSession session;
  final Future<void> Function() onConsult;

  @override
  State<DestinationCepField> createState() => _DestinationCepFieldState();
}

class _DestinationCepFieldState extends State<DestinationCepField> {
  late final TextEditingController _controller;
  String? _error;
  bool _working = false;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ViaCepService.formatCep(widget.session.postalCode ?? ''));
  }

  @override
  void didUpdateWidget(covariant DestinationCepField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_editing && widget.session.postalCode != null) {
      _controller.text = ViaCepService.formatCep(widget.session.postalCode!);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() { _working = true; _error = null; });
    try {
      await widget.session.setPostalCode(_controller.text);
      await widget.onConsult();
      if (mounted) setState(() => _editing = false);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = widget.session.locationLabel;
    if (widget.session.postalCode != null && !_editing && location != null) {
      return Row(children: [
        const Icon(Icons.local_shipping_outlined, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text('Entrega para $location')),
        TextButton(onPressed: () => setState(() => _editing = true), child: const Text('Alterar CEP')),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Calcule a entrega', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SizedBox(width: 190, child: TextField(
          controller: _controller,
          keyboardType: TextInputType.number,
          maxLength: 9,
          decoration: const InputDecoration(labelText: 'CEP de destino', hintText: '00000-000', counterText: ''),
          onSubmitted: (_) => _submit(),
        )),
        FilledButton(onPressed: _working ? null : _submit, child: Text(_working ? 'Consultando…' : 'Consultar')),
      ]),
      if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      if (widget.session.locationError != null) Text(widget.session.locationError!),
      const Text('Usaremos este CEP para mostrar frete e prazo em cada oferta.'),
    ]);
  }
}

class OfferShippingSummary extends StatelessWidget {
  const OfferShippingSummary({super.key, required this.session, required this.productId, required this.offerId, required this.freeShipping});
  final ShippingSession session;
  final String productId;
  final String offerId;
  final bool freeShipping;

  @override
  Widget build(BuildContext context) {
    final quote = session.offerQuote(productId, offerId);
    final options = (quote?['options'] as List? ?? []).whereType<Map<String, dynamic>>().toList();
    final location = session.locationLabel;
    final currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
    String message;
    if (session.postalCode == null) {
      message = freeShipping ? 'Frete grátis · informe o CEP para ver o prazo' : 'Informe o CEP acima para ver frete e prazo';
    } else if (session.loading(productId)) {
      message = 'Calculando entrega…';
    } else if (quote?['error'] != null) {
      message = quote!['error'].toString();
    } else if (options.isNotEmpty) {
      final cheapest = options.first;
      final delivery = cheapest['deliveryTime'];
      final time = delivery is num ? 'até ${delivery.toInt()} dias úteis' : 'prazo a confirmar';
      message = freeShipping ? 'Frete grátis · $time' : 'Frete a partir de ${currency.format(cheapest['price'])} · $time';
    } else {
      message = session.error(productId) ?? 'Frete indisponível para esta oferta.';
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (location != null) Text('Entrega para $location', style: const TextStyle(fontSize: 11)),
      Text(message, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      if (options.isNotEmpty) Text('Menor opção: ${options.first['company']} · ${options.first['name']}', style: const TextStyle(fontSize: 11)),
      if (options.isNotEmpty) const Text('Valor e prazo estimados para 1 unidade. Escolha a entrega no checkout.', style: TextStyle(fontSize: 10)),
      if (quote?['error'] != null || session.error(productId) != null)
        TextButton(onPressed: () => session.retryProduct(productId), child: const Text('Tentar novamente')),
    ]);
  }
}
