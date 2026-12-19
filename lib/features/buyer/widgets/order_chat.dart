import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/services/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/order_format.dart';

/// Motivos aceitos pelo servidor.
const disputeReasons = ['Não recebi o produto', 'Produto com defeito', 'Produto diferente do anunciado', 'Outro problema'];

const _warning = Color(0xFFB45309);

/// Conversa entre comprador e vendedor, com a reclamação dentro dela.
class OrderChat extends StatefulWidget {
  const OrderChat({
    super.key,
    required this.orderId,
    required this.api,
    required this.onOrderChanged,
    this.onLoaded,
    this.asAdmin = false,
  });

  final String orderId;
  final ApiClient api;
  final bool asAdmin;

  /// A situação do pedido ou da reclamação mudou: a página precisa recarregar.
  final VoidCallback onOrderChanged;

  /// As mensagens apareceram pela primeira vez.
  final VoidCallback? onLoaded;

  @override
  State<OrderChat> createState() => _OrderChatState();
}

class _OrderChatState extends State<OrderChat> {
  static const _interval = Duration(seconds: 10);

  final _input = TextEditingController();
  final _scroll = ScrollController();
  late final Timer _timer;
  List<Map<String, dynamic>>? _messages;
  Map<String, dynamic>? _dispute;
  String _role = '';
  String _status = '';
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(_interval, (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (state == null || state == AppLifecycleState.resumed) _load();
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await widget.api.getOrderChat(widget.orderId, asAdmin: widget.asAdmin);
      if (!mounted) return;
      final dispute = data['dispute'] is Map<String, dynamic> ? data['dispute'] as Map<String, dynamic> : null;
      final status = data['status']?.toString() ?? '';
      final first = _messages == null;
      final changed = !first && (dispute?['status'] != _dispute?['status'] || status != _status);
      setState(() {
        _messages = (data['items'] as List? ?? []).whereType<Map<String, dynamic>>().toList();
        _dispute = dispute;
        _role = data['role']?.toString() ?? '';
        _status = status;
        _error = null;
      });
      if (first) widget.onLoaded?.call();
      if (changed) widget.onOrderChanged();
    } catch (error) {
      // Uma falha passageira não apaga a conversa que já está na tela.
      if (mounted && _messages == null) setState(() => _error = error);
    }
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (_busy) return false;
    setState(() => _busy = true);
    var done = false;
    try {
      await action();
      done = true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error'), backgroundColor: AppColors.error));
      }
    }
    if (mounted) await _load();
    if (mounted) setState(() => _busy = false);
    return done;
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final sent = await _run(() => widget.api.sendOrderMessage(widget.orderId, text, asAdmin: widget.asAdmin));
    if (!sent || !mounted) return;
    // Preserva o que foi digitado enquanto a mensagem era enviada.
    if (_input.text.trim() == text) _input.clear();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _openDispute() async {
    final result = await showDialog<(String, String)>(context: context, builder: (_) => const _DisputeDialog());
    if (result == null || !mounted) return;
    await _run(() => widget.api.openDispute(widget.orderId, reason: result.$1, description: result.$2));
  }

  Future<void> _resolveDispute() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Encerrar reclamação?'),
        content: const Text('Encerre só se o problema foi resolvido: o valor da venda será desbloqueado para o vendedor. A conversa continua disponível.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Encerrar')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() => widget.api.resolveDispute(widget.orderId, asAdmin: widget.asAdmin));
  }

  @override
  Widget build(BuildContext context) {
    final messages = _messages;
    final open = _dispute?['status'] == 'open' && _status != 'cancelled';
    final canDispute = _role == 'buyer' && !open && const ['paid', 'shipped', 'delivered'].contains(_status);
    final small = GoogleFonts.inter(fontSize: 12, color: AppColors.grey600);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            switch (_role) {
              'buyer' => 'Conversa com o vendedor',
              'seller' => 'Conversa com o comprador',
              _ => 'Conversa do pedido',
            },
            style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.grey900),
          ),
          if (canDispute)
            TextButton.icon(
              onPressed: _busy ? null : _openDispute,
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              icon: const Icon(Icons.report_problem_outlined, size: 18),
              label: const Text('Abrir reclamação'),
            ),
        ],
      ),
      Text('A equipe da Ofertia pode ler esta conversa para ajudar em uma reclamação.', style: small),
      const SizedBox(height: 12),
      if (open) ...[_disputeBanner(), const SizedBox(height: 12)],
      if (messages == null)
        SizedBox(
          height: 120,
          child: Center(
            child: _error == null
                ? const CircularProgressIndicator()
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('$_error', style: small, textAlign: TextAlign.center),
                    TextButton(onPressed: _load, child: const Text('Carregar conversa')),
                  ]),
          ),
        )
      else
        Container(
          height: messages.isEmpty ? 110 : 320,
          decoration: BoxDecoration(color: AppColors.grey50, borderRadius: BorderRadius.circular(10)),
          child: messages.isEmpty
              ? Center(child: Text('Nenhuma mensagem ainda.', style: small))
              // Invertida para abrir e permanecer na mensagem mais recente.
              : ListView.builder(
                  controller: _scroll,
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) => _bubble(messages[messages.length - 1 - index]),
                ),
        ),
      const SizedBox(height: 12),
      if (_status == 'cancelled')
        Text('Este pedido foi cancelado e a conversa está encerrada.', style: small)
      else if (messages != null)
        Row(children: [
          Expanded(
            child: TextField(
              key: const Key('chat-input'),
              controller: _input,
              maxLength: 1000,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: const InputDecoration(hintText: 'Escreva uma mensagem', counterText: ''),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: 'Enviar mensagem',
            onPressed: _busy ? null : _send,
            icon: const Icon(Icons.send, size: 20),
          ),
        ]),
    ]);
  }

  Widget _disputeBanner() => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Reclamação aberta: ${_dispute?['reason'] ?? ''}',
              style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: _warning)),
          const SizedBox(height: 4),
          Text(
            _role == 'seller'
                ? 'O valor desta venda está bloqueado. Responda aqui e combine a solução: o comprador encerra quando estiver resolvido.'
                : 'O vendedor foi avisado e o valor da venda fica bloqueado até a reclamação ser encerrada.',
            style: GoogleFonts.inter(fontSize: 13, color: AppColors.grey800),
          ),
          if (_role != 'seller')
            TextButton(
              onPressed: _busy ? null : _resolveDispute,
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: const Text('Problema resolvido, encerrar'),
            ),
        ]),
      );

  Widget _bubble(Map<String, dynamic> message) {
    final from = message['from'];
    final mine = from == _role;
    final date = asDate(message['createdAt']);
    final time = date == null ? '' : DateFormat('dd/MM HH:mm', 'pt_BR').format(date);
    if (message['kind'] == 'resolved') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text('${message['text']} $time',
            textAlign: TextAlign.center, style: GoogleFonts.inter(fontSize: 12, color: AppColors.grey600)),
      );
    }
    final dispute = message['kind'] == 'dispute';
    final author = mine
        ? 'Você'
        : switch (from) { 'buyer' => 'Comprador', 'seller' => 'Vendedor', _ => 'Equipe Ofertia' };
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        margin: EdgeInsets.only(top: 4, bottom: 4, left: mine ? 32 : 0, right: mine ? 0 : 32),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: dispute ? const Color(0xFFFEF3C7) : (mine ? AppColors.primarySurface : Colors.white),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: dispute ? const Color(0xFFFCD34D) : AppColors.grey200),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            '$author${dispute ? ' abriu uma reclamação' : ''} • $time',
            style: GoogleFonts.inter(
                fontSize: 11, fontWeight: FontWeight.w600, color: dispute ? _warning : AppColors.grey600),
          ),
          const SizedBox(height: 2),
          SelectableText('${message['text']}',
              style: GoogleFonts.inter(fontSize: 13, height: 1.4, color: AppColors.grey900)),
        ]),
      ),
    );
  }
}

class _DisputeDialog extends StatefulWidget {
  const _DisputeDialog();

  @override
  State<_DisputeDialog> createState() => _DisputeDialogState();
}

class _DisputeDialogState extends State<_DisputeDialog> {
  final _description = TextEditingController();
  String? _reason;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _reason != null && _description.text.trim().length >= 10;
    return AlertDialog(
      title: const Text('Abrir reclamação'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('O vendedor e a equipe da Ofertia serão avisados. A solução é combinada nesta conversa.'),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final reason in disputeReasons)
                ChoiceChip(
                  label: Text(reason),
                  selected: _reason == reason,
                  onSelected: (_) => setState(() => _reason = reason),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(
              key: const Key('dispute-description'),
              controller: _description,
              maxLength: 1000,
              minLines: 3,
              maxLines: 6,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'O que aconteceu?', helperText: 'Pelo menos 10 caracteres'),
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Voltar')),
        FilledButton(
          onPressed: ready ? () => Navigator.pop(context, (_reason!, _description.text.trim())) : null,
          child: const Text('Enviar reclamação'),
        ),
      ],
    );
  }
}
