import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/order_format.dart';
import '../../../core/widgets/reputation.dart';
import '../widgets/order_chat.dart';
import '../widgets/order_rating.dart';

/// Abre a página de pagamento da Stripe na mesma aba.
Future<void> openPaymentPage(String url) async {
  if (!await launchUrl(Uri.parse(url), webOnlyWindowName: '_self')) {
    throw const ApiException('Não foi possível abrir a página de pagamento.');
  }
}

/// Pedido visto pelo comprador, pelo vendedor ou pelo admin.
class OrderScreen extends StatefulWidget {
  const OrderScreen({
    super.key,
    required this.orderId,
    this.asAdmin = false,
    this.returnedFromPayment = false,
    this.openChat = false,
    this.api,
  });

  final String orderId;
  final bool asAdmin;

  /// O comprador acabou de voltar da Stripe: a confirmação pode levar alguns segundos.
  final bool returnedFromPayment;

  /// Quem vem da notificação de mensagem já cai na conversa.
  final bool openChat;
  final ApiClient? api;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  late final ApiClient _api = widget.api ?? ApiClient();
  Map<String, dynamic>? _order;
  late String _role = widget.asAdmin ? 'admin' : 'buyer';
  String _paymentMode = 'disabled';
  Object? _error;
  Map<String, dynamic>? _counterpart;
  Map<String, dynamic>? _myRating;
  final _chatKey = GlobalKey();
  bool _busy = false;
  Timer? _timer;
  int _checksLeft = 0;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void didUpdateWidget(covariant OrderScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.orderId != widget.orderId) {
      _order = null;
      _open();
    } else if (widget.openChat && !oldWidget.openChat) {
      _showChat();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _open() {
    _checksLeft = widget.returnedFromPayment ? 6 : 0;
    _load();
  }

  void _showChat() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _chatKey.currentContext;
        if (target != null) Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 300));
      });

  Future<void> _load() async {
    _timer?.cancel();
    final id = widget.orderId;
    try {
      final data = await _api.getOrder(id);
      if (!mounted || id != widget.orderId) return;
      setState(() {
        _order = data['item'] as Map<String, dynamic>;
        _role = widget.asAdmin ? 'admin' : data['role']?.toString() ?? 'buyer';
        _paymentMode = data['paymentMode']?.toString() ?? 'disabled';
        _counterpart = data['counterpart'] as Map<String, dynamic>?;
        _myRating = data['myRating'] as Map<String, dynamic>?;
        _error = null;
      });
      if (_status == 'pending' && _checksLeft > 0) {
        _checksLeft--;
        _timer = Timer(const Duration(seconds: 3), _load);
      }
    } catch (error) {
      if (mounted && id == widget.orderId) setState(() => _error = error);
    }
  }

  String get _status => _order?['status']?.toString() ?? 'pending';

  void _message(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? AppColors.error : AppColors.success));
  }

  Future<void> _run(Future<void> Function() action, {String? success}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (success != null) _message(success);
    } catch (error) {
      _message('$error', error: true);
    }
    // Recarrega também após um erro: a situação pode ter mudado no servidor.
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _pay() => _run(() async {
        final result = await _api.startPayment(widget.orderId);
        final url = result['url'];
        if (url is String) await openPaymentPage(url);
      });

  Future<void> _simulate(bool approved) => _run(
        () => _api.simulatePayment(widget.orderId, approved: approved),
        success: approved ? 'Pagamento de teste aprovado.' : 'Pagamento de teste recusado.',
      );

  Future<void> _update(String action, String success, {String? trackingCode}) => _run(
        () => _api.updateOrder(widget.orderId, action, trackingCode: trackingCode, asAdmin: widget.asAdmin),
        success: success,
      );

  Future<void> _confirm(String title, String text, String button, VoidCallback onConfirm) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(button)),
        ],
      ),
    );
    if (confirmed == true && mounted) onConfirm();
  }

  Future<void> _ship() async {
    var tracking = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Informar envio'),
        content: TextField(
          autofocus: true,
          maxLength: 60,
          onChanged: (value) => tracking = value,
          decoration: const InputDecoration(labelText: 'Código de rastreio (opcional)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirmar envio')),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _update('ship', 'Envio registrado. O comprador foi avisado.', trackingCode: tracking.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final Widget content;
    if (order == null) {
      content = _error == null
          ? const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()))
          : _card([
              Text('$_error', textAlign: TextAlign.center, style: GoogleFonts.inter(color: AppColors.grey700)),
              const SizedBox(height: 8),
              Center(child: TextButton(onPressed: _load, child: const Text('Tentar novamente'))),
            ]);
    } else {
      content = _content(order);
    }
    final (backLabel, backRoute) = switch (_role) {
      'admin' => ('Pedidos', '/admin/orders'),
      'seller' => ('Minhas vendas', '/buyer/hub?tab=2'),
      _ => ('Minhas compras', '/buyer/hub?tab=1'),
    };
    return ColoredBox(
      color: AppColors.background,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => context.go(backRoute),
                    icon: const Icon(Icons.arrow_back, size: 18),
                    label: Text(backLabel),
                  ),
                ),
                const SizedBox(height: 8),
                content,
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(Map<String, dynamic> order) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _details(order),
          if (order['sellerUid'] != null) ...[
            const SizedBox(height: 16),
            KeyedSubtree(
              key: _chatKey,
              child: _card([
                OrderChat(
                  key: ValueKey(widget.orderId),
                  orderId: widget.orderId,
                  api: _api,
                  asAdmin: widget.asAdmin,
                  onOrderChanged: _load,
                  // Só rola depois que as mensagens ocupam o espaço delas.
                  onLoaded: widget.openChat ? _showChat : null,
                ),
              ]),
            ),
          ],
        ],
      );

  Widget _details(Map<String, dynamic> order) {
    final summary = [_summary(order), const SizedBox(height: 16), _delivery(order)];
    final action = [..._actions(order), ..._rating()];
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth < 760
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [_header(order), const SizedBox(height: 16), ...action, ...summary],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(order),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: summary)),
                    if (action.isNotEmpty) ...[
                      const SizedBox(width: 16),
                      Expanded(flex: 4, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: action)),
                    ],
                  ],
                ),
              ],
            ),
    );
  }

  Widget _header(Map<String, dynamic> order) {
    final created = asDate(order['createdAt']);
    final reason = order['cancelReason']?.toString();
    return _card([
      Text(orderTitle(order), style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.grey900)),
      const SizedBox(height: 4),
      SelectableText(
        ['Pedido #${order['id']}', if (created != null) DateFormat("d 'de' MMM 'de' y, HH:mm", 'pt_BR').format(created)].join(' • '),
        style: GoogleFonts.inter(fontSize: 12, color: AppColors.grey600),
      ),
      const SizedBox(height: 14),
      Text(
        orderStatusLabel(order),
        style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: orderStatusColor(order)),
      ),
      if (_counterpart case final person?) ...[
        const SizedBox(height: 8),
        InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => showReputation(context, api: _api, uid: '${person['uid']}', role: '${person['role']}'),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Text(person['role'] == 'seller' ? 'Vendedor: ' : 'Comprador: ',
                  style: GoogleFonts.inter(fontSize: 13, color: AppColors.grey700)),
              Flexible(
                child: ReputationLabel(
                    reputation: person['reputation'] as Map<String, dynamic>? ?? const {}, fontSize: 13),
              ),
            ]),
          ),
        ),
      ],
      if (_status == 'cancelled' && reason != null) Text(reason, style: GoogleFonts.inter(color: AppColors.grey700)),
      if (_status != 'cancelled') ...[const SizedBox(height: 14), _progress()],
    ]);
  }

  Widget _progress() {
    const steps = ['Pedido', 'Pago', 'Enviado', 'Entregue'];
    final current = switch (_status) { 'paid' => 1, 'shipped' => 2, 'delivered' || 'completed' => 3, _ => 0 };
    return Row(
      children: [
        for (final (index, label) in steps.indexed)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: index == steps.length - 1 ? 0 : 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: index <= current ? AppColors.success : AppColors.grey200,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: index == current ? FontWeight.w700 : FontWeight.w500,
                      color: index <= current ? AppColors.grey800 : AppColors.grey500,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _summary(Map<String, dynamic> order) {
    final shipping = order['shipping'] is Map ? order['shipping'] as Map : const {};
    final payment = order['payment'] is Map ? order['payment'] as Map : const {};
    final paid = order['paidAt'] != null;
    return _card([
      _title('Resumo'),
      for (final item in orderItems(order))
        _line('${item['quantity'] ?? 1}x ${item['name'] ?? 'Produto'}', formatMoney(item['unitPrice'])),
      _line(
        'Frete ${shipping['company'] ?? ''} ${shipping['serviceName'] ?? ''}'.trim(),
        asDouble(shipping['shippingPrice']) == 0 ? 'Grátis' : formatMoney(shipping['shippingPrice']),
      ),
      _line('Total', formatMoney(order['total']), strong: true),
      const Divider(height: 24),
      _line('Pagamento', paymentMethodLabel(payment['method'])),
      if (payment['provider'] == 'mock' && paid)
        Text('Pagamento de teste: nenhum valor foi cobrado.', style: GoogleFonts.inter(fontSize: 12, color: AppColors.grey600)),
      if (_role != 'buyer' && paid) ...[
        _line('Taxa da plataforma', formatMoney(order['platformFee'])),
        _line('Vendedor recebe', formatMoney(order['sellerNet']), strong: true),
      ],
      if (_role == 'admin') ...[
        _line('Comprador', order['customerEmail']?.toString() ?? '${order['customerUid'] ?? ''}'),
        _line('Vendedor', order['sellerName']?.toString() ?? '${order['sellerUid'] ?? ''}'),
      ],
    ]);
  }

  Widget _delivery(Map<String, dynamic> order) {
    final address = order['deliveryAddress'];
    final shipping = order['shipping'] is Map ? order['shipping'] as Map : const {};
    final tracking = order['trackingCode']?.toString() ?? '';
    final days = shipping['deliveryTime'];
    String field(String key) => address is Map ? address[key]?.toString().trim() ?? '' : '';
    String join(Iterable<String> values, String separator) => values.where((value) => value.isNotEmpty).join(separator);
    return _card([
      _title('Entrega'),
      if (address is Map)
        SelectableText(
          join([
            field('name'),
            join([field('street'), field('number'), field('complement')], ', '),
            join([field('neighborhood'), join([field('city'), field('state')], ' - ')], ', '),
            if (field('cep').isNotEmpty) 'CEP ${field('cep')}',
            if (field('phone').isNotEmpty) 'Telefone ${field('phone')}',
          ], '\n'),
          style: GoogleFonts.inter(fontSize: 13, height: 1.5, color: AppColors.grey800),
        )
      else
        Text(
          _role == 'seller' && _status == 'pending'
              ? 'O endereço aparece aqui quando o pagamento for aprovado.'
              : 'Endereço não registrado neste pedido.',
          style: GoogleFonts.inter(fontSize: 13, color: AppColors.grey600),
        ),
      if (days is num) ...[const SizedBox(height: 8), _line('Prazo estimado', 'até ${days.toInt()} dias úteis')],
      if (tracking.isNotEmpty) ...[
        const SizedBox(height: 8),
        SelectableText('Rastreio: $tracking', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
      ],
    ]);
  }

  List<Widget> _actions(Map<String, dynamic> order) {
    final payment = order['payment'] is Map ? order['payment'] as Map : const {};
    final children = <Widget>[];
    Widget button(String label, VoidCallback onPressed) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: FilledButton(
            onPressed: _busy ? null : onPressed,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            child: Text(label),
          ),
        );
    Widget secondary(String label, VoidCallback onPressed) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: TextButton(
            onPressed: _busy ? null : onPressed,
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(42), foregroundColor: AppColors.error),
            child: Text(label),
          ),
        );
    Widget text(String value) =>
        Text(value, style: GoogleFonts.inter(fontSize: 13, height: 1.4, color: AppColors.grey700));

    final cancelPending = secondary(
      'Cancelar pedido',
      () => _confirm('Cancelar pedido?', 'O produto volta a ficar disponível para outras pessoas.', 'Cancelar pedido',
          () => _update('cancel', 'Pedido cancelado.')),
    );

    if (_status == 'pending' && _role == 'buyer') {
      final expires = asDate(order['expiresAt']);
      if (payment['status'] == 'processing') {
        children.addAll([
          _title('Confirmando pagamento'),
          text('Assim que o pagamento for confirmado, avisaremos você e o vendedor.'),
          button('Atualizar situação', () => _run(() async {})),
        ]);
      } else {
        children.addAll([
          _title('Pagar ${formatMoney(order['total'])}'),
          if (payment['status'] == 'declined') ...[
            Text('O pagamento foi recusado. Você pode tentar de novo.',
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.error)),
            const SizedBox(height: 6),
          ],
          if (expires != null) text('Reservado para você até ${DateFormat.Hm('pt_BR').format(expires)}.'),
          if (_paymentMode == 'stripe') button('Pagar com ${paymentMethodLabel(payment['method'])}', _pay),
          if (_paymentMode == 'mock') ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(8)),
              child: text('Ambiente de teste: nada será cobrado. Escolha o resultado do pagamento.'),
            ),
            button('Simular pagamento aprovado', () => _simulate(true)),
            secondary('Simular pagamento recusado', () => _simulate(false)),
          ],
          if (_paymentMode == 'disabled')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: text('O pagamento está indisponível no momento. Tente mais tarde.'),
            ),
        ]);
      }
      children.add(cancelPending);
    } else if (_status == 'pending' && _role == 'admin') {
      children.addAll([_title('Aguardando pagamento'), text('A reserva vence sozinha se o pagamento não acontecer.'), cancelPending]);
    } else if (_status == 'paid' && _role != 'buyer') {
      children.addAll([
        _title('Enviar o produto'),
        text('Poste com a transportadora escolhida pelo comprador e informe o envio aqui.'),
        button('Informar envio', _ship),
      ]);
    } else if (_status == 'shipped' && _role != 'seller') {
      children.addAll([
        _title('Produto a caminho'),
        text('Confirme quando o produto chegar.'),
        button(
          'Confirmar entrega',
          () => _confirm('Confirmar entrega?', 'Confirme só depois de receber o produto.', 'Recebi o produto',
              () => _update('deliver', 'Entrega confirmada.')),
        ),
      ]);
    }
    if (_role == 'admin' && (_status == 'paid' || _status == 'shipped')) {
      children.add(secondary(
        'Cancelar e estornar',
        () => _confirm('Cancelar e estornar?', 'O comprador recebe ${formatMoney(order['total'])} de volta e a venda sai do saldo do vendedor.',
            'Estornar', () => _update('cancel', 'Pedido cancelado e estornado.')),
      ));
    }
    if (children.isEmpty) return const [];
    return [_card(children), const SizedBox(height: 16)];
  }

  List<Widget> _rating() => _status != 'delivered' || _counterpart == null
      ? const []
      : [
          _card([
            OrderRating(
              ratesSeller: _counterpart!['role'] == 'seller',
              mine: _myRating,
              busy: _busy,
              onSubmit: (stars, comment) => _run(
                () => _api.rateOrder(widget.orderId, stars: stars, comment: comment),
                success: 'Avaliação enviada. Obrigado!',
              ),
            ),
          ]),
          const SizedBox(height: 16),
        ];

  Widget _card(List<Widget> children) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.grey200),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.grey900)),
      );

  Widget _line(String label, String value, {bool strong = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(label, style: GoogleFonts.inter(fontSize: 13, color: AppColors.grey700))),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: GoogleFonts.inter(
                  fontSize: strong ? 15 : 13,
                  fontWeight: strong ? FontWeight.w700 : FontWeight.w600,
                  color: AppColors.grey900,
                ),
              ),
            ),
          ],
        ),
      );
}
