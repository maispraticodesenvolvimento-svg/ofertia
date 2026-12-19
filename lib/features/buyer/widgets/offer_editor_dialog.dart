import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/services/api_client.dart';
import '../../../core/theme/app_theme.dart';

class OfferEditorDialog extends StatefulWidget {
  const OfferEditorDialog({super.key, required this.offer, this.onGoToProduct});

  final Map<String, dynamic> offer;
  final VoidCallback? onGoToProduct;

  static Future<bool> show(BuildContext context, Map<String, dynamic> offer, {VoidCallback? onGoToProduct}) async {
    return await showDialog<bool>(
          context: context,
          builder: (_) => OfferEditorDialog(offer: offer, onGoToProduct: onGoToProduct),
        ) ??
        false;
  }

  @override
  State<OfferEditorDialog> createState() => _OfferEditorDialogState();
}

class _OfferEditorDialogState extends State<OfferEditorDialog> {
  late final TextEditingController _price = TextEditingController(text: widget.offer['price']?.toString() ?? '');
  late final TextEditingController _shipping = TextEditingController(text: widget.offer['shippingPrice']?.toString() ?? '0');
  late final TextEditingController _notes = TextEditingController(text: widget.offer['notes']?.toString() ?? '');
  late String _condition = widget.offer['condition']?.toString() ?? 'Novo';
  late bool _freeShipping = widget.offer['freeShipping'] == true;
  bool _saving = false;

  @override
  void dispose() {
    _price.dispose();
    _shipping.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final productId = widget.offer['productId']?.toString() ?? '';
    final offerId = widget.offer['id']?.toString() ?? '';
    final price = double.tryParse(_price.text.replaceAll(',', '.'));
    if (productId.isEmpty || offerId.isEmpty || price == null || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Informe um preço válido para esta oferta.')));
      return;
    }

    setState(() => _saving = true);
    try {
      await ApiClient().updateProductOffer(productId, offerId, {
        'price': price,
        'condition': _condition,
        'freeShipping': _freeShipping,
        'shippingPrice': double.tryParse(_shipping.text.replaceAll(',', '.')) ?? 0,
        'notes': _notes.text.trim(),
        'paymentMethods': widget.offer['paymentMethods'] ?? [],
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSell = widget.offer['type'] == 'sell';
    final conditionValue = const ['Novo', 'Seminovo', 'Usado'].contains(_condition) ? _condition : 'Novo';
    final contentWidth = (MediaQuery.sizeOf(context).width - 96).clamp(220.0, 420.0).toDouble();

    return AlertDialog(
      backgroundColor: const Color(0xFFE9E8F0),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      title: Text(
        'Detalhes individuais da oferta',
        style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 18, color: AppColors.grey900),
      ),
      content: SizedBox(
        width: contentWidth,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.offer['productName']?.toString() ?? 'Produto',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(fontWeight: FontWeight.w500, fontSize: 14, color: AppColors.grey900),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Preço (R\$)'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: conditionValue,
                selectedItemBuilder: (context) => const [
                  Align(alignment: Alignment.centerLeft, child: Text('Novo')),
                  Align(alignment: Alignment.centerLeft, child: Text('Seminovo')),
                  Align(alignment: Alignment.centerLeft, child: Text('Usado')),
                ],
                decoration: const InputDecoration(labelText: 'Condição'),
                items: const [
                  DropdownMenuItem(value: 'Novo', child: Text('Novo (Na embalagem lacrada)')),
                  DropdownMenuItem(value: 'Seminovo', child: Text('Seminovo (Excelente estado)')),
                  DropdownMenuItem(value: 'Usado', child: Text('Usado (Funcionando perfeitamente)')),
                ],
                onChanged: _saving ? null : (value) => setState(() => _condition = value ?? conditionValue),
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Frete grátis', style: GoogleFonts.inter(fontSize: 14, color: AppColors.grey800)),
                value: _freeShipping,
                onChanged: _saving ? null : (value) => setState(() => _freeShipping = value),
              ),
              if (!_freeShipping) ...[
                const SizedBox(height: 4),
                TextField(
                  controller: _shipping,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Valor do frete (R\$)'),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                minLines: 3,
                maxLines: 3,
                decoration: const InputDecoration(hintText: 'Observações'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isSell ? 'Oferta de venda' : 'Oferta de compra',
                      style: GoogleFonts.inter(color: AppColors.grey600, fontSize: 12),
                    ),
                  ),
                  if (widget.onGoToProduct != null)
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onGoToProduct!.call();
                      },
                      child: const Text('Ir para produto'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        SizedBox(
          width: contentWidth,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Fechar')),
              FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Salvando…' : 'Salvar')),
            ],
          ),
        ),
      ],
    );
  }
}
