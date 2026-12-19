import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../utils/order_format.dart';

const _starColor = Color(0xFFF59E0B);

/// Nota de 0 a 5 e, para vendedores, o total de vendas.
class ReputationLabel extends StatelessWidget {
  const ReputationLabel({super.key, required this.reputation, this.fontSize = 11});

  final Map<String, dynamic> reputation;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final count = asDouble(reputation['count']).toInt();
    final average = reputation['average'];
    final sales = reputation['sales'];
    final rated = count > 0 && average is num;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(rated ? Icons.star_rounded : Icons.star_outline_rounded,
          size: fontSize + 4, color: rated ? _starColor : AppColors.grey400),
      const SizedBox(width: 3),
      Flexible(
        child: Text(
          [
            rated ? '${average.toStringAsFixed(1).replaceAll('.', ',')} ($count)' : 'Sem avaliações',
            if (sales is num) '${sales.toInt()} ${sales.toInt() == 1 ? 'venda' : 'vendas'}',
          ].join(' • '),
          style: GoogleFonts.inter(fontSize: fontSize, fontWeight: FontWeight.w600, color: AppColors.grey700),
        ),
      ),
    ]);
  }
}

/// Estrelas já dadas, apenas para leitura.
class StarsView extends StatelessWidget {
  const StarsView({super.key, required this.stars, this.size = 18});

  final int stars;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$stars de 5 estrelas',
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 1; i <= 5; i++)
            Icon(i <= stars ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: _starColor),
        ]),
      );
}

/// Escolha de 0 a 5. Começa sem nota para que o zero seja uma escolha, e não um esquecimento.
class StarsInput extends StatelessWidget {
  const StarsInput({super.key, required this.value, required this.onChanged});

  final int? value;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (var i = 1; i <= 5; i++)
            IconButton(
              tooltip: '$i de 5',
              visualDensity: VisualDensity.compact,
              onPressed: onChanged == null ? null : () => onChanged!(i),
              icon: Icon(i <= (value ?? 0) ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 32, color: _starColor),
            ),
          ChoiceChip(
            label: const Text('0 estrela'),
            selected: value == 0,
            onSelected: onChanged == null ? null : (_) => onChanged!(0),
          ),
        ],
      );
}

/// Comentários recebidos por uma pessoa como vendedora ou compradora.
Future<void> showReputation(BuildContext context, {required ApiClient api, required String uid, required String role}) {
  final future = api.getReputation(uid);
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(role == 'seller' ? 'Reputação como vendedor' : 'Reputação como comprador'),
      content: SizedBox(
        width: 420,
        child: FutureBuilder<Map<String, dynamic>>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.hasError) return Text('${snapshot.error}');
            final data = snapshot.data?[role];
            if (data is! Map<String, dynamic>) {
              return const SizedBox(height: 80, child: Center(child: CircularProgressIndicator()));
            }
            final recent = (data['recent'] as List? ?? []).whereType<Map<String, dynamic>>();
            return SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                ReputationLabel(reputation: data, fontSize: 14),
                for (final rating in recent) ...[
                  const Divider(height: 24),
                  StarsView(stars: asDouble(rating['stars']).toInt()),
                  if ('${rating['comment'] ?? ''}'.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('${rating['comment']}', style: GoogleFonts.inter(fontSize: 13, color: AppColors.grey800)),
                    ),
                ],
              ]),
            );
          },
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar'))],
    ),
  );
}

/// As duas notas do próprio usuário. Não aparece enquanto carrega nem se falhar.
class MyReputation extends StatefulWidget {
  const MyReputation({super.key, required this.uid, this.api});

  final String uid;
  final ApiClient? api;

  @override
  State<MyReputation> createState() => _MyReputationState();
}

class _MyReputationState extends State<MyReputation> {
  late final ApiClient _api = widget.api ?? ApiClient();
  late final Future<Map<String, dynamic>> _future = _api.getReputation(widget.uid)..ignore();

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) => Wrap(spacing: 12, runSpacing: 4, children: [
          for (final (role, label) in const [('seller', 'Como vendedor'), ('buyer', 'Como comprador')])
            if (snapshot.data?[role] case final Map<String, dynamic> reputation)
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => showReputation(context, api: _api, uid: widget.uid, role: role),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('$label: ', style: GoogleFonts.inter(fontSize: 12, color: AppColors.grey600)),
                    Flexible(child: ReputationLabel(reputation: reputation, fontSize: 12)),
                  ]),
                ),
              ),
        ]),
      );
}
