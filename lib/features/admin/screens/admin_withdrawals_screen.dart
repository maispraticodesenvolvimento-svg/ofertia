import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/services/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/order_format.dart';

class AdminWithdrawalsScreen extends StatefulWidget {
  const AdminWithdrawalsScreen({super.key, this.api});

  final ApiClient? api;

  @override
  State<AdminWithdrawalsScreen> createState() => _AdminWithdrawalsScreenState();
}

class _AdminWithdrawalsScreenState extends State<AdminWithdrawalsScreen> {
  late final ApiClient _api = widget.api ?? ApiClient();
  late Future<List<Map<String, dynamic>>> _items = _api.getWithdrawals();
  bool _busy = false;

  Future<void> _review(Map<String, dynamic> item, bool approve) async {
    if (approve) {
      // Uma reclamação pode ter sido aberta depois que a lista carregou: confere antes do Pix.
      setState(() => _busy = true);
      try {
        final items = await _api.getWithdrawals();
        if (!mounted) return;
        setState(() {
          _items = Future.value(items);
        });
        if (items.any((row) => row['id'] == item['id'] && (row['blocked'] == true || row['status'] != 'pending'))) return;
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error'), backgroundColor: AppColors.error));
        }
        return;
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      if (!mounted) return;
    }
    final amount = formatMoney(item['amount']);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(approve ? 'Marcar como pago?' : 'Recusar saque?'),
        content: Text(approve
            ? 'Faça antes o Pix de $amount para a chave ${item['pixKey']}. O sistema não envia o dinheiro.'
            : 'O valor de $amount volta ao saldo do vendedor.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(approve ? 'Já fiz o Pix' : 'Recusar')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _api.reviewWithdrawal(userId: '${item['userId']}', id: '${item['id']}', approve: approve);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error'), backgroundColor: AppColors.error));
      }
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _items = _api.getWithdrawals();
      });
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
        future: _items,
        builder: (context, snapshot) {
          final items = snapshot.data ?? const <Map<String, dynamic>>[];
          return ListView(padding: const EdgeInsets.all(24), children: [
            Text('Saques', style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.grey900)),
            Text('Faça o Pix pelo seu banco e confirme aqui.', style: GoogleFonts.inter(fontSize: 13, color: AppColors.grey600)),
            const SizedBox(height: 20),
            if (snapshot.connectionState != ConnectionState.done)
              const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
            else if (snapshot.hasError)
              Text('${snapshot.error}')
            else if (items.isEmpty)
              Text('Nenhum saque solicitado.', style: GoogleFonts.inter(color: AppColors.grey600))
            else
              ...items.map(_card),
          ]);
        },
      );

  Widget _card(Map<String, dynamic> item) {
    final date = asDate(item['createdAt']);
    final pending = item['status'] == 'pending';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.grey200),
      ),
      child: Wrap(
        spacing: 24,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(formatMoney(item['amount']), style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w700)),
            SelectableText('Pix ${item['pixType']}: ${item['pixKey']}', style: GoogleFonts.inter(fontSize: 13)),
            Text(
              ['${item['userEmail'] ?? item['userId']}', if (date != null) DateFormat.yMMMd('pt_BR').format(date)].join(' • '),
              style: GoogleFonts.inter(fontSize: 12, color: AppColors.grey600),
            ),
            if (pending && item['blocked'] == true)
              Text('Bloqueado por reclamação aberta: não faça o Pix.',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.error)),
          ]),
          if (pending)
            Wrap(spacing: 8, children: [
              TextButton(onPressed: _busy ? null : () => _review(item, false), child: const Text('Recusar')),
              FilledButton(
                  onPressed: _busy || item['blocked'] == true ? null : () => _review(item, true),
                   child: const Text('Marcar como pago')),
            ])
          else
            Text(
              withdrawalStatusLabel(item['status']),
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                color: item['status'] == 'approved' ? AppColors.success : AppColors.error,
              ),
            ),
        ],
      ),
    );
  }
}
