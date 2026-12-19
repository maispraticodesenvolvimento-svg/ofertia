import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';

final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

double asDouble(dynamic value) => value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

String formatMoney(dynamic value) => _currency.format(asDouble(value));

DateTime? asDate(dynamic value) => value is num ? DateTime.fromMillisecondsSinceEpoch(value.toInt()) : null;

List<Map> orderItems(Map<String, dynamic> order) => (order['items'] as List? ?? []).whereType<Map>().toList();

String orderTitle(Map<String, dynamic> order) {
  final names = orderItems(order).map((item) => item['name']?.toString() ?? '').where((name) => name.isNotEmpty);
  return names.isEmpty ? 'Pedido #${order['id']}' : names.join(', ');
}

bool hasOpenDispute(Map<String, dynamic> order) {
  final dispute = order['dispute'];
  return dispute is Map && dispute['status'] == 'open' && order['status'] != 'cancelled';
}

String orderStatusLabel(Map<String, dynamic> order) =>
    '${_statusLabel(order)}${hasOpenDispute(order) ? ' • Reclamação aberta' : ''}';

String _statusLabel(Map<String, dynamic> order) {
  final payment = order['payment'];
  final paymentStatus = payment is Map ? payment['status']?.toString() : null;
  return switch (order['status']?.toString()) {
    null || 'pending' => switch (paymentStatus) {
        'processing' => 'Confirmando pagamento',
        'declined' => 'Pagamento recusado',
        _ => 'Aguardando pagamento',
      },
    'paid' => 'Pago',
    'shipped' => 'Enviado',
    'delivered' => 'Entregue',
    'completed' => 'Concluído',
    'cancelled' || 'canceled' => paymentStatus == 'refunded' ? 'Cancelado e estornado' : 'Cancelado',
    final other => other,
  };
}

Color orderStatusColor(Map<String, dynamic> order) => switch (order['status']?.toString()) {
      _ when hasOpenDispute(order) => AppColors.error,
      'paid' || 'shipped' || 'delivered' || 'completed' => AppColors.success,
      'cancelled' || 'canceled' => AppColors.error,
      _ => const Color(0xFFB45309),
    };

String paymentMethodLabel(dynamic id) => switch (id?.toString()) {
      'pix' => 'Pix',
      'credit_card' => 'Cartão de Crédito',
      'boleto' => 'Boleto',
      null => 'Não informado',
      final other => other,
    };

IconData paymentMethodIcon(dynamic id) => switch (id?.toString()) {
      'pix' => Icons.qr_code_2_rounded,
      'credit_card' => Icons.credit_card_rounded,
      'boleto' => Icons.receipt_long_rounded,
      _ => Icons.payment_rounded,
    };

String withdrawalStatusLabel(dynamic status) => switch (status?.toString()) {
      'approved' => 'Pago',
      'rejected' => 'Recusado',
      _ => 'Em análise',
    };
