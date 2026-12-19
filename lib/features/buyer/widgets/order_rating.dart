import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/order_format.dart';
import '../../../core/widgets/reputation.dart';

/// Avaliação da outra parte depois que o pedido foi recebido.
class OrderRating extends StatefulWidget {
  const OrderRating({super.key, required this.ratesSeller, required this.mine, required this.busy, required this.onSubmit});

  final bool ratesSeller;

  /// O que o usuário já avaliou, ou nulo.
  final Map<String, dynamic>? mine;
  final bool busy;
  final void Function(int stars, String comment) onSubmit;

  @override
  State<OrderRating> createState() => _OrderRatingState();
}

class _OrderRatingState extends State<OrderRating> {
  final _comment = TextEditingController();
  int? _stars;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final who = widget.ratesSeller ? 'vendedor' : 'comprador';
    final mine = widget.mine;
    final title = GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.grey900);
    final text = GoogleFonts.inter(fontSize: 13, height: 1.4, color: AppColors.grey700);
    if (mine != null) {
      final comment = '${mine['comment'] ?? ''}';
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Sua avaliação do $who', style: title),
        const SizedBox(height: 8),
        StarsView(stars: asDouble(mine['stars']).toInt(), size: 24),
        if (comment.isNotEmpty) ...[const SizedBox(height: 6), Text(comment, style: text)],
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Avalie o $who', style: title),
      const SizedBox(height: 4),
      Text('Sua nota forma a reputação no site e não pode ser alterada depois.', style: text),
      const SizedBox(height: 8),
      StarsInput(value: _stars, onChanged: widget.busy ? null : (value) => setState(() => _stars = value)),
      const SizedBox(height: 8),
      TextField(
        controller: _comment,
        maxLength: 500,
        minLines: 1,
        maxLines: 4,
        decoration: const InputDecoration(labelText: 'Comentário (opcional)'),
      ),
      const SizedBox(height: 4),
      FilledButton(
        onPressed: _stars == null || widget.busy ? null : () => widget.onSubmit(_stars!, _comment.text.trim()),
        child: const Text('Enviar avaliação'),
      ),
    ]);
  }
}
