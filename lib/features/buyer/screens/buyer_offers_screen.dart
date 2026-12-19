import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/services/api_client.dart';
import '../../../core/theme/app_theme.dart';

class BuyerOffersScreen extends StatefulWidget {
  const BuyerOffersScreen({super.key, this.initialType = 'sell', this.productId});

  final String initialType;
  final String? productId;

  @override
  State<BuyerOffersScreen> createState() => _BuyerOffersScreenState();
}

class _BuyerOffersScreenState extends State<BuyerOffersScreen> {
  final _api = ApiClient();
  final _minPrice = TextEditingController();
  final _maxPrice = TextEditingController();
  final _seller = TextEditingController();
  late String _type;
  late Future<List<Map<String, dynamic>>> _offers;
  String _sort = 'relevant';
  final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  @override
  void initState() {
    super.initState();
    _type = widget.initialType == 'buy' ? 'buy' : 'sell';
    _offers = _api.getMarketplaceOffers(type: _type);
  }

  @override
  void dispose() {
    _minPrice.dispose();
    _maxPrice.dispose();
    _seller.dispose();
    super.dispose();
  }

  void _selectType(String type) {
    setState(() {
      _type = type;
      _offers = _api.getMarketplaceOffers(type: type);
    });
    final productQuery = widget.productId == null ? '' : '&productId=${Uri.encodeComponent(widget.productId!)}';
    context.go('/buyer/offers?type=$type$productQuery');
  }

  double? _price(String value) => double.tryParse(value.trim().replaceAll(',', '.'));

  List<Map<String, dynamic>> _filtered(List<Map<String, dynamic>> offers) {
    final min = _price(_minPrice.text);
    final max = _price(_maxPrice.text);
    final vendor = _seller.text.trim().toLowerCase();
    final filtered = offers.where((offer) {
      if (widget.productId != null && offer['productId']?.toString() != widget.productId) return false;
      final price = (offer['price'] as num?)?.toDouble() ?? double.tryParse('${offer['price']}') ?? 0;
      final name = offer['userName']?.toString().toLowerCase() ?? '';
      return (min == null || price >= min) && (max == null || price <= max) && name.contains(vendor);
    }).toList();
    switch (_sort) {
      case 'low':
        filtered.sort((a, b) => _offerPrice(a).compareTo(_offerPrice(b)));
        break;
      case 'high':
        filtered.sort((a, b) => _offerPrice(b).compareTo(_offerPrice(a)));
        break;
      case 'sales':
        filtered.sort((a, b) => _intValue(b['soldCount']).compareTo(_intValue(a['soldCount'])));
        break;
      case 'seller':
        filtered.sort((a, b) => (a['userName']?.toString() ?? '').toLowerCase().compareTo((b['userName']?.toString() ?? '').toLowerCase()));
        break;
      default:
        filtered.sort((a, b) {
          final sales = _intValue(b['soldCount']).compareTo(_intValue(a['soldCount']));
          return sales != 0 ? sales : _intValue(b['createdAt']).compareTo(_intValue(a['createdAt']));
        });
    }
    return filtered;
  }

  double _offerPrice(Map<String, dynamic> offer) =>
      (offer['price'] as num?)?.toDouble() ?? double.tryParse('${offer['price']}') ?? 0;

  int _intValue(dynamic value) => value is num ? value.toInt() : int.tryParse('$value') ?? 0;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final accent = _type == 'sell' ? const Color(0xFF00A650) : const Color(0xFF3483FA);
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _offers,
      builder: (context, snapshot) {
        final offers = _filtered(snapshot.data ?? const []);
        final filters = _buildFilters(accent);
        final listing = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${offers.length} oferta${offers.length == 1 ? '' : 's'} encontrada${offers.length == 1 ? '' : 's'}',
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.grey700))),
            DropdownButtonHideUnderline(child: DropdownButton<String>(
              value: _sort,
              onChanged: (value) => setState(() => _sort = value ?? 'relevant'),
              items: const [
                DropdownMenuItem(value: 'relevant', child: Text('Mais relevantes')),
                DropdownMenuItem(value: 'low', child: Text('Menor preço')),
                DropdownMenuItem(value: 'high', child: Text('Maior preço')),
                DropdownMenuItem(value: 'sales', child: Text('Mais vendidos')),
                DropdownMenuItem(value: 'seller', child: Text('Vendedor')),
              ],
            )),
          ]),
          const SizedBox(height: 12),
          if (snapshot.connectionState == ConnectionState.waiting)
            const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()))
          else if (snapshot.hasError)
            _empty(snapshot.error.toString(), Icons.cloud_off_outlined)
          else if (offers.isEmpty)
            _empty('Não encontramos ofertas com esses filtros.', Icons.local_offer_outlined)
          else
            ...offers.map((offer) => _offerCard(offer, accent)),
        ]);

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 14, vertical: 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Ofertas', style: GoogleFonts.inter(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.grey900)),
            const SizedBox(height: 4),
            Text('Encontre oportunidades de compra e venda publicadas pela comunidade.',
                style: GoogleFonts.inter(fontSize: 13, color: AppColors.grey600)),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.grey200)),
              child: Row(children: [
                _typeTab('sell', 'Ofertas de Venda', Icons.sell_outlined, const Color(0xFF00A650)),
                _typeTab('buy', 'Ofertas de Compra', Icons.handshake_outlined, const Color(0xFF3483FA)),
              ]),
            ),
            const SizedBox(height: 18),
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 255, child: filters),
                const SizedBox(width: 22),
                Expanded(child: listing),
              ])
            else ...[
              Card(color: Colors.white, elevation: 0, child: ExpansionTile(
                title: Text('Filtros', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
                leading: const Icon(Icons.tune),
                children: [Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 16), child: filters)],
              )),
              const SizedBox(height: 12),
              listing,
            ],
          ]),
        );
      },
    );
  }

  Widget _typeTab(String type, String label, IconData icon, Color color) {
    final selected = _type == type;
    return Expanded(child: InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _selectType(type),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(color: selected ? color.withValues(alpha: 0.1) : Colors.transparent, borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 18, color: selected ? color : AppColors.grey500),
          const SizedBox(width: 8),
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 13, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? color : AppColors.grey600))),
        ]),
      ),
    ));
  }

  Widget _buildFilters(Color accent) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.grey200)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(Icons.tune, size: 18, color: accent), const SizedBox(width: 8), Text('Filtrar ofertas', style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800))]),
          const SizedBox(height: 16),
          Text('Faixa de preço', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.grey700)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: _minPrice, onChanged: (_) => setState(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(isDense: true, prefixText: 'R\$ ', hintText: 'Mínimo'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _maxPrice, onChanged: (_) => setState(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(isDense: true, prefixText: 'R\$ ', hintText: 'Máximo'))),
          ]),
          const SizedBox(height: 16),
          Text('Vendedor', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.grey700)),
          const SizedBox(height: 8),
          TextField(controller: _seller, onChanged: (_) => setState(() {}), decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.person_search_outlined, size: 18), hintText: 'Nome do vendedor')),
          const SizedBox(height: 18),
          Text('Ordenar por', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.grey700)),
          for (final option in const [
            ('relevant', 'Mais relevantes'), ('low', 'Menor preço'), ('high', 'Maior preço'), ('sales', 'Mais vendidos'), ('seller', 'Vendedor'),
          ])
            RadioListTile<String>(contentPadding: EdgeInsets.zero, dense: true, visualDensity: VisualDensity.compact, title: Text(option.$2, style: GoogleFonts.inter(fontSize: 12)), value: option.$1, groupValue: _sort, activeColor: accent, onChanged: (value) => setState(() => _sort = value ?? 'relevant')),
          TextButton.icon(onPressed: () => setState(() { _minPrice.clear(); _maxPrice.clear(); _seller.clear(); _sort = 'relevant'; }), icon: const Icon(Icons.restart_alt, size: 17), label: const Text('Limpar filtros')),
        ]),
      );

  Widget _offerCard(Map<String, dynamic> offer, Color accent) {
    final price = _offerPrice(offer);
    final image = offer['productImage']?.toString() ?? '';
    final isSell = _type == 'sell';
    return InkWell(
      onTap: () => context.go('/buyer/product/${Uri.encodeComponent(offer['productId']?.toString() ?? '')}'),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.grey200)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(borderRadius: BorderRadius.circular(9), child: SizedBox(width: 92, height: 92, child: _image(image))),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(offer['productName']?.toString() ?? 'Produto', maxLines: 2, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.grey900)),
            const SizedBox(height: 5),
            Text('${offer['productCategory'] ?? ''}  •  ${isSell ? offer['condition'] ?? 'Novo' : 'Oferta de compra'}', style: GoogleFonts.inter(fontSize: 11, color: AppColors.grey500)),
            const SizedBox(height: 8),
            Text(_currency.format(price), style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w800, color: accent)),
            const SizedBox(height: 4),
            Wrap(spacing: 10, runSpacing: 3, children: [
              _meta(Icons.person_outline, offer['userName']?.toString() ?? 'Usuário'),
              if (offer['freeShipping'] == true) _meta(Icons.local_shipping_outlined, 'Frete grátis'),
              if (isSell) _meta(Icons.inventory_2_outlined, '${offer['productStock'] ?? 0} em estoque'),
            ]),
            if ((offer['notes']?.toString() ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(offer['notes'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 12, color: AppColors.grey600)),
            ],
          ])),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right, color: AppColors.grey400),
        ]),
      ),
    );
  }

  Widget _image(String value) {
    try {
      if (value.startsWith('data:')) return Image.memory(base64Decode(value.split(',').last), fit: BoxFit.cover);
      if (value.startsWith('http')) return Image.network(value, fit: BoxFit.cover);
    } catch (_) {}
    return Container(color: AppColors.grey100, child: const Icon(Icons.image_outlined, color: AppColors.grey400, size: 32));
  }

  Widget _meta(IconData icon, String label) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 13, color: AppColors.grey500), const SizedBox(width: 4), Text(label, style: GoogleFonts.inter(fontSize: 11, color: AppColors.grey600))]);

  Widget _empty(String message, IconData icon) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(34),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.grey200)),
        child: Column(children: [Icon(icon, color: AppColors.grey400, size: 36), const SizedBox(height: 10), Text(message, textAlign: TextAlign.center, style: GoogleFonts.inter(color: AppColors.grey600))]),
      );
}
