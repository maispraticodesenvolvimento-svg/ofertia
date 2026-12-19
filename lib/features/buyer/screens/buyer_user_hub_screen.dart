import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/services/api_client.dart';
import '../../../core/services/favorites_service.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/reputation.dart';
import '../../../core/utils/order_format.dart';
import '../../../core/widgets/complete_profile_dialog.dart';
import '../../../core/widgets/product_image.dart';
import '../widgets/account_desktop_shell.dart';
import '../widgets/account_profile_details.dart';
import '../widgets/account_records_view.dart';
import '../widgets/offer_editor_dialog.dart';

class BuyerUserHubScreen extends StatefulWidget {
  const BuyerUserHubScreen({super.key, this.initialTab, this.onTabSelectionChanged, this.api});

  final int? initialTab;
  final ValueChanged<bool>? onTabSelectionChanged;

  /// Substituível em testes.
  final ApiClient? api;

  @override
  State<BuyerUserHubScreen> createState() => _BuyerUserHubScreenState();
}

class _BuyerUserHubScreenState extends State<BuyerUserHubScreen> {
  int? _selectedTab;
  late final ApiClient _api = widget.api ?? ApiClient();
  final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  // Nulos até a seção que os usa ser aberta.
  Future<Map<String, dynamic>>? _userOffers;
  Future<Map<String, dynamic>>? _finance;
  Future<List<Map<String, dynamic>>>? _orders;
  Future<List<Map<String, dynamic>>>? _sales;
  Future<List<Map<String, dynamic>>>? _favorites;

  // Miniaturas e categorias dos pedidos: chegam depois da lista.
  Map<String, Map<String, dynamic>> _orderProducts = const {};

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab == null ? null : widget.initialTab!.clamp(0, 4).toInt();
    // O primeiro frame sai sem dados; as requisições só começam com a página já aberta.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(_loadSelected);
    });
  }

  @override
  void didUpdateWidget(covariant BuyerUserHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Um link, como o de uma notificação, pode apontar para outra seção da página já aberta.
    if (widget.initialTab != null && widget.initialTab != oldWidget.initialTab) {
      _selectedTab = widget.initialTab!.clamp(0, 4).toInt();
      _loadSelected();
    }
  }

  /// Busca somente o que a seção aberta precisa, uma única vez.
  /// O ignore() cobre uma falha anterior ao próximo frame; o FutureBuilder ainda a exibe.
  void _loadSelected() {
    switch (_selectedTab) {
      case 0:
        _userOffers ??= _api.getUserOffers()..ignore();
      case 1:
        if (_orders == null) {
          final orders = _orders = _api.getOrders();
          _loadOrderProducts(orders, sales: false);
        }
      case 2:
        if (_sales == null) {
          // Reservas que venceram sem pagamento não chegaram a ser vendas.
          final sales = _sales = _api.getOrders(sales: true).then((orders) =>
              orders.where((order) => order['status'] != 'cancelled' || order['paidAt'] != null).toList());
          _loadOrderProducts(sales, sales: true);
        }
      case 4:
        _favorites ??= _api.getFavorites()..ignore();
      default:
        _finance ??= _api.getUserFinance()..ignore();
    }
  }

  Future<void> _loadOrderProducts(Future<List<Map<String, dynamic>>> orders, {required bool sales}) async {
    try {
      if ((await orders).isEmpty) return;
      // As miniaturas só aparecem no layout de desktop.
      if (!mounted || !isAccountDesktop(context)) return;
      final products = await _api.getOrderProducts(sales: sales);
      if (mounted) setState(() => _orderProducts = {..._orderProducts, ...products});
    } catch (_) {
      // Complemento visual: sem ele a lista continua utilizável com o ícone padrão.
    }
  }

  void _refresh() {
    setState(() {
      _userOffers = null;
      _finance = null;
      _orders = null;
      _sales = null;
      _favorites = null;
      _loadSelected();
    });
  }

  void _selectTab(int? index) {
    setState(() {
      _selectedTab = index;
      _loadSelected();
    });
    widget.onTabSelectionChanged?.call(index != null);
  }

  Future<void> _chooseProfilePhoto() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 640, maxHeight: 640);
    if (file == null || !mounted) return;
    try {
      final bytes = await file.readAsBytes();
      final ext = file.name.split('.').last.toLowerCase();
      final mime = ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg';
      final updated = await _api.updateProfile({'profilePhoto': 'data:$mime;base64,${base64Encode(bytes)}'});
      SessionService.instance.updateLocalUser(updated);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error));
    }
  }

  Future<void> _removeFavorite(String productId) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (FavoritesService.instance.contains(productId)) {
        await FavoritesService.instance.toggle(productId);
      } else {
        await _api.setFavorite(productId, false);
      }
      if (mounted) setState(() => _favorites = _api.getFavorites()..ignore());
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('$error'), backgroundColor: AppColors.error));
    }
  }

  Future<void> _deleteOffer(String offerId, String? productId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar oferta?'),
        content: const Text('Esta oferta será removida do catálogo e não poderá mais ser aceita por outros usuários.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Voltar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sim, cancelar'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _api.deleteUserOffer(offerId, productId: productId);
      _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Oferta removida com sucesso.'), backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _openWithdrawalDialog(double availableBalance) async {
    final amountCtrl = TextEditingController();
    final pixKeyCtrl = TextEditingController();
    String pixType = 'CPF';

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.account_balance_wallet_outlined, color: AppColors.primary),
              const SizedBox(width: 8),
              Text('Solicitar Saque PIX', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Saldo disponível: ${_currency.format(availableBalance)}',
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: const Color(0xFF00A650)),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Valor do Saque (R\$) *', hintText: '0,00'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: pixType,
                decoration: const InputDecoration(labelText: 'Tipo de Chave PIX'),
                items: const [
                  DropdownMenuItem(value: 'CPF', child: Text('CPF / CNPJ')),
                  DropdownMenuItem(value: 'EMAIL', child: Text('E-mail')),
                  DropdownMenuItem(value: 'PHONE', child: Text('Telefone / Celular')),
                  DropdownMenuItem(value: 'RANDOM', child: Text('Chave Aleatória')),
                ],
                onChanged: (v) => setDlgState(() => pixType = v ?? 'CPF'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pixKeyCtrl,
                decoration: const InputDecoration(labelText: 'Chave PIX *'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () async {
                final amt = double.tryParse(amountCtrl.text.replaceAll(',', '.')) ?? 0;
                if (amt <= 0 || amt > availableBalance) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Valor inválido ou superior ao saldo disponível.')),
                  );
                  return;
                }
                if (pixKeyCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Informe sua chave PIX.')),
                  );
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Confirmar Saque'),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      try {
        final amt = double.parse(amountCtrl.text.replaceAll(',', '.'));
        await _api.requestWithdrawal(
          amount: amt,
          pixKey: pixKeyCtrl.text.trim(),
          pixType: pixType,
        );
        _refresh();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Solicitação de saque enviada com sucesso!'), backgroundColor: AppColors.success),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isAccountDesktop(context)) return _buildDesktop();
    final wide = MediaQuery.sizeOf(context).width > 900;
    final horizontalInset = wide ? 32.0 : 16.0;
    final session = SessionService.instance;
    final isComplete = session.isProfileComplete;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalInset),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, animation) => SizeTransition(
                  sizeFactor: animation,
                  axisAlignment: -1,
                  child: FadeTransition(opacity: animation, child: child),
                ),
                child: _selectedTab == null
                    ? Padding(
                        key: const ValueKey('profile-user-card'),
                        padding: const EdgeInsets.only(top: 24, bottom: 24),
                        child: _buildProfileCard(session, isComplete),
                      )
                    : const SizedBox.shrink(key: ValueKey('hidden-profile-user-card')),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: _selectedTab == null ? horizontalInset : 0),
              child: _buildTabNavigation(wide, fullWidth: _selectedTab != null),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: horizontalInset),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: child),
                  child: _selectedTab == null
                      ? _buildInitialMetrics(wide)
                      : Padding(
                          key: ValueKey<int>(_selectedTab!),
                          padding: const EdgeInsets.only(top: 12),
                          child: _selectedTabContent(),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── DESKTOP: BARRA LATERAL + PÁGINA INTEIRA ──────────────────────────────
  Widget _buildDesktop() => Scaffold(
        backgroundColor: Colors.white,
        body: AccountDesktopShell(
          selectedTab: _selectedTab,
          onSelect: _selectTab,
          child: KeyedSubtree(
            key: ValueKey('desktop-$_selectedTab'),
            child: switch (_selectedTab) {
              0 => _buildDesktopOffers(),
              1 => _buildDesktopOrders(sales: false),
              2 => _buildDesktopOrders(sales: true),
              4 => _buildDesktopFavorites(),
              3 => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [const AccountPageTitle('Faturamento'), Expanded(child: _buildFinanceTab())],
                ),
              _ => _buildDesktopProfile(),
            },
          ),
        ),
      );

  Widget _buildDesktopProfile() => ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const AccountPageTitle('Meu perfil'),
          FutureBuilder<Map<String, dynamic>>(
            future: _finance,
            builder: (context, snap) {
              final loading = snap.connectionState != ConnectionState.done;
              // Um erro aqui fica restrito aos cartões: os dados do usuário continuam visíveis.
              if (!loading && snap.hasError) return _pending(snap)!;
              return GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: MediaQuery.sizeOf(context).width >= 1200 ? 4 : 2,
                  mainAxisExtent: 88,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                children: loading
                    ? List.generate(
                        4,
                        (_) => DecoratedBox(
                          decoration: BoxDecoration(color: AppColors.grey100, borderRadius: BorderRadius.circular(12)),
                        ),
                      )
                    : _metricCards(snap.data),
              );
            },
          ),
          const SizedBox(height: 20),
          AccountProfileDetails(
            api: _api,
            avatar: _profileAvatar(
              SessionService.instance.currentUser?['profilePhoto']?.toString(),
              background: AppColors.primary,
            ),
            onChangePhoto: _chooseProfilePhoto,
            onEdit: () async {
              final saved = await CompleteProfileDialog.editProfile(context);
              if (saved && mounted) setState(() {});
            },
          ),
        ],
      );

  Widget _buildDesktopOrders({required bool sales}) => FutureBuilder<List<Map<String, dynamic>>>(
        future: sales ? _sales : _orders,
        builder: (context, snap) => AccountRecordsView(
          title: sales ? 'Minhas vendas' : 'Minhas compras',
          searchHint: sales ? 'Busque por venda...' : 'Busque por compra...',
          dateLabel: sales ? 'Data da venda' : 'Data da compra',
          categoryLabel: 'Categorias',
          emptyMessage: sales ? _noSales : 'Você ainda não realizou compras pelo sistema.',
          emptyIcon: sales ? Icons.storefront_outlined : Icons.shopping_bag_outlined,
          pending: _pending(snap),
          records: [for (final order in snap.data ?? const <Map<String, dynamic>>[]) _orderRecord(order, sale: sales)],
        ),
      );

  static const _noSales = 'Nenhuma venda até o momento. Suas ofertas publicadas ficam em "Minhas ofertas".';

  AccountRecord _orderRecord(Map<String, dynamic> order, {required bool sale}) {
    final items = orderItems(order);
    final productId = items.isEmpty ? '' : items.first['productId']?.toString() ?? '';
    final product = _orderProducts[productId];
    final date = asDate(order['createdAt']);
    final payable = !sale && _canPay(order);
    void open() => _openOrder(order);
    return AccountRecord(
      id: order['id']?.toString() ?? '',
      title: orderTitle(order),
      subtitle: [orderStatusLabel(order), if (date != null) _formatDate(date)].join(' • '),
      price: formatMoney(sale && items.isNotEmpty ? items.first['unitPrice'] : order['total']),
      date: date,
      category: product?['category']?.toString(),
      imageDataUrl: product?['image']?.toString(),
      secondaryLabel: payable ? 'Pagar agora' : sale ? 'Ver produto' : 'Comprar novamente',
      onSecondary: payable
          ? open
          : productId.isEmpty
              ? null
              : () => context.go('/buyer/product/$productId'),
      onDetails: open,
    );
  }

  bool _canPay(Map<String, dynamic> order) =>
      order['status'] == 'pending' && (order['payment'] as Map?)?['status'] != 'processing';

  void _openOrder(Map<String, dynamic> order) => context.go('/buyer/order/${order['id']}');

  Widget _buildDesktopFavorites() => FutureBuilder<List<Map<String, dynamic>>>(
        future: _favorites,
        builder: (context, snap) => AccountRecordsView(
          title: 'Meus favoritos',
          searchHint: 'Busque por favorito...',
          dateLabel: 'Data em que salvou',
          categoryLabel: 'Categorias',
          emptyMessage: _noFavorites,
          emptyIcon: Icons.favorite_border,
          pending: _pending(snap),
          records: [
            for (final item in snap.data ?? const <Map<String, dynamic>>[])
              AccountRecord(
                id: '${item['id']}',
                title: '${item['name']}',
                subtitle: _favoriteSubtitle(item),
                price: formatMoney(item['price']),
                date: asDate(item['favoritedAt']),
                category: item['category']?.toString(),
                imageDataUrl: item['image']?.toString(),
                secondaryLabel: 'Remover',
                onSecondary: () => _removeFavorite('${item['id']}'),
                onDetails: () => context.go('/buyer/product/${item['id']}'),
              ),
          ],
        ),
      );

  static const _noFavorites = 'Toque no coração de um produto para salvá-lo aqui.';

  String _favoriteSubtitle(Map<String, dynamic> item) => [
        if (item['category'] != null) '${item['category']}',
        if (item['available'] == false) 'Indisponível',
      ].join(' • ');

  Widget _buildDesktopOffers() => FutureBuilder<Map<String, dynamic>>(
        future: _userOffers,
        builder: (context, snap) => AccountRecordsView(
          title: 'Minhas ofertas',
          searchHint: 'Busque por oferta...',
          dateLabel: 'Data da oferta',
          categoryLabel: 'Tipo de oferta',
          emptyMessage: 'Você ainda não publicou nenhuma oferta de compra ou venda.',
          emptyIcon: Icons.local_offer_outlined,
          pending: _pending(snap),
          records: [
            for (final offer in (snap.data?['items'] as List? ?? []).whereType<Map<String, dynamic>>()) _offerRecord(offer),
          ],
        ),
      );

  bool _offerOpen(Map<String, dynamic> offer) => offer['status'] == null || offer['status'] == 'active';

  bool _awaitingPurchase(Map<String, dynamic> offer) =>
      offer['type'] == 'buy' && offer['status'] == 'accepted' && offer['productId'] != null;

  void _finishPurchase(Map<String, dynamic> offer) =>
      context.go('/buyer/checkout/offer/${offer['productId']}/${offer['id']}');

  String _offerStatus(Map<String, dynamic> offer) => switch (offer['status']?.toString()) {
        'reserved' => 'Reservada, aguardando pagamento',
        'accepted' => 'Aceita, falta concluir a compra',
        'sold' => 'Vendida',
        'completed' => 'Comprada',
        'cancelled' => 'Cancelada pelo vendedor',
        _ => offer['exclusiveTo'] != null ? 'Aguardando o comprador' : 'Ativa',
      };

  Future<void> _editOffer(Map<String, dynamic> offer) async {
    if (_awaitingPurchase(offer)) return _finishPurchase(offer);
    final productId = offer['productId']?.toString();
    void goToProduct() => context.go('/buyer/product/$productId');
    // Depois de reservada, aceita ou vendida, a oferta não pode mais ser editada.
    if (!_offerOpen(offer) || offer['exclusiveTo'] != null) {
      if (productId != null) goToProduct();
      return;
    }
    final changed = await OfferEditorDialog.show(context, offer, onGoToProduct: productId == null ? null : goToProduct);
    if (changed && mounted) _refresh();
  }

  AccountRecord _offerRecord(Map<String, dynamic> offer) {
    final type = offer['type'] == 'sell' ? 'Oferta de venda' : 'Oferta de compra';
    final date = asDate(offer['createdAt']);
    final productId = offer['productId']?.toString();
    return AccountRecord(
      id: offer['id']?.toString() ?? '',
      title: offer['productName']?.toString() ?? 'Produto',
      subtitle: [
        type,
        _offerStatus(offer),
        offer['condition']?.toString() ?? 'Novo',
        if (offer['freeShipping'] == true) 'Frete grátis',
        if (date != null) _formatDate(date),
      ].join(' • '),
      price: formatMoney(offer['price']),
      date: date,
      category: type,
      imageDataUrl: offer['productImage']?.toString(),
      secondaryLabel: _offerOpen(offer)
          ? 'Cancelar oferta'
          : _awaitingPurchase(offer)
              ? 'Concluir compra'
              : 'Ver produto',
      onSecondary: _offerOpen(offer)
          ? () => _deleteOffer(offer['id'].toString(), productId)
          : _awaitingPurchase(offer)
          ? () => _finishPurchase(offer)
          : productId == null
              ? null
              : () => context.go('/buyer/product/$productId'),
      onDetails: () => _editOffer(offer),
    );
  }

  String _formatDate(DateTime date) => DateFormat.yMMMd('pt_BR').format(date);

  /// Carregando ou erro; null quando os dados estão prontos.
  Widget? _pending(AsyncSnapshot<Object?> snap) {
    // `none` também conta: é o intervalo entre abrir a página e iniciar a busca.
    if (snap.connectionState != ConnectionState.done) {
      return isAccountDesktop(context) ? const AccountSkeleton() : const Center(child: CircularProgressIndicator());
    }
    if (!snap.hasError) return null;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 48, color: AppColors.grey400),
          const SizedBox(height: 12),
          Text(
            'Não foi possível carregar: ${snap.error}',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 14, color: AppColors.grey600),
          ),
          TextButton(onPressed: _refresh, child: const Text('Tentar novamente')),
        ],
      ),
    );
  }

  List<Widget> _metricCards(Map<String, dynamic>? data) {
    final fin = data?['finance'] as Map<String, dynamic>? ?? {};
    final balance = NumberFormat().tryParse(fin['availableBalance']?.toString() ?? '0')?.toDouble() ?? (fin['availableBalance'] is num ? (fin['availableBalance'] as num).toDouble() : 0.0);
    final totalSold = NumberFormat().tryParse(fin['totalSold']?.toString() ?? '0')?.toDouble() ?? (fin['totalSold'] is num ? (fin['totalSold'] as num).toDouble() : 0.0);
    final salesCount = fin['salesCount'] ?? 0;
    final activeCount = fin['activeOffersCount'] ?? 0;
    return [
      _metricCard('Saldo Disponível', _currency.format(balance), Icons.account_balance_wallet_outlined, const Color(0xFF00A650)),
      _metricCard('Total Faturado', _currency.format(totalSold), Icons.trending_up, const Color(0xFF3483FA)),
      _metricCard('Vendas Realizadas', '$salesCount pedido(s)', Icons.shopping_bag_outlined, const Color(0xFF8338EC)),
      _metricCard('Ofertas Ativas', '$activeCount oferta(s)', Icons.local_offer_outlined, const Color(0xFFFF006E)),
    ];
  }

  Widget _buildProfileCard(SessionService session, bool isComplete) {
    return Container(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 14 : 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [AppColors.primaryDark, AppColors.primary]),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x15000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: LayoutBuilder(builder: (context, box) {
        final compact = box.maxWidth < 600;
        final addr = session.address;
        final city = addr?['city']?.toString() ?? '';
        final state = addr?['state']?.toString() ?? '';
        final edit = IconButton(
          tooltip: 'Editar dados do perfil',
          onPressed: () async {
            final res = await CompleteProfileDialog.editProfile(context);
            if (res && mounted) setState(() {});
          },
          icon: const Icon(Icons.edit_outlined, size: 20),
          style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.primary),
          constraints: const BoxConstraints.tightFor(width: 40, height: 40),
          padding: EdgeInsets.zero,
        );
        final location = [city, state].where((value) => value.trim().isNotEmpty).join(' ');
        return SizedBox(
          height: compact ? 92 : 104,
          child: Row(
            children: [
              _profileAvatar(session.currentUser?['profilePhoto']?.toString()),
              SizedBox(width: compact ? 12 : 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              session.displayName,
                              style: GoogleFonts.inter(fontSize: compact ? 18 : 20, fontWeight: FontWeight.w800, color: Colors.white),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        edit,
                      ],
                    ),
                    const SizedBox(height: 2),
                    Align(alignment: Alignment.centerLeft, child: _profileStatus(isComplete)),
                    const Spacer(),
                    if (location.isNotEmpty)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(color: Colors.white70, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildInitialMetrics(bool wide) {
    return SingleChildScrollView(
      key: const ValueKey('profile-metrics'),
      padding: const EdgeInsets.only(top: 22, bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FutureBuilder<Map<String, dynamic>>(
          future: _finance,
          builder: (context, snap) {
            return GridView.count(
              crossAxisCount: wide ? 4 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: wide ? 2.1 : 1.7,
              children: _metricCards(snap.data),
            );
          },
        ),
          if (SessionService.instance.currentUser?['uid'] case final uid?) ...[
            const SizedBox(height: 16),
            MyReputation(key: ValueKey(uid), uid: '$uid', api: _api),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => signOut(context),
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Sair da conta'),
          ),
        ],
      ),
    );
  }

  Widget _buildTabNavigation(bool wide, {required bool fullWidth}) {
    const tabs = [
      (label: 'Ofertas', icon: Icons.local_offer_outlined),
      (label: 'Compras', icon: Icons.shopping_cart_outlined),
      (label: 'Vendas', icon: Icons.storefront_outlined),
      (label: 'Faturamento', icon: Icons.payments_outlined),
      (label: 'Favoritos', icon: Icons.favorite_border),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: fullWidth ? BorderRadius.zero : BorderRadius.circular(12),
        border: fullWidth ? null : Border.all(color: AppColors.grey200),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_selectedTab != null) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                tooltip: 'Voltar ao perfil',
                onPressed: () => _selectTab(null),
                icon: const Icon(Icons.arrow_back),
                color: AppColors.grey700,
              ),
            ),
            const SizedBox(height: 5),
          ],
          Row(
            children: List.generate(tabs.length, (index) {
              final selected = _selectedTab == index;
              final tab = tabs[index];
              return Expanded(
                child: Material(
                  color: selected ? AppColors.primary.withValues(alpha: 0.06) : Colors.transparent,
                  child: InkWell(
                    onTap: () => _selectTab(index),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(tab.icon, size: 18, color: selected ? AppColors.primary : AppColors.grey600),
                              const SizedBox(height: 4),
                              Text(
                                tab.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w700,
                                  fontSize: wide ? 11 : 10,
                                  color: selected ? AppColors.primary : AppColors.grey600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(height: 3, color: selected ? AppColors.primary : Colors.transparent),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _selectedTabContent() => switch (_selectedTab) {
        0 => _buildOffersTab(),
        1 => _buildOrdersTab(sales: false),
        2 => _buildOrdersTab(sales: true),
        4 => _buildFavoritesTab(),
        3 => _buildFinanceTab(),
        _ => const SizedBox.shrink(),
      };

  Widget _profileStatus(bool complete) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: (complete ? const Color(0xFF00A650) : const Color(0xFFFFB703)).withValues(alpha: 0.25), borderRadius: BorderRadius.circular(6)),
    child: Text(complete ? 'Cadastro Completo' : 'Cadastro Incompleto', style: GoogleFonts.inter(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
  );

  Widget _profileAvatar(String? dataUrl, {Color? background}) => GestureDetector(
    onTap: _chooseProfilePhoto,
    child: CircleAvatar(
      radius: 30,
      backgroundColor: background ?? Colors.white.withValues(alpha: 0.2),
      backgroundImage: dataUrl != null && dataUrl.contains(',') ? MemoryImage(base64Decode(dataUrl.substring(dataUrl.indexOf(',') + 1))) : null,
      child: dataUrl == null || !dataUrl.contains(',') ? const Icon(Icons.person, color: Colors.white, size: 34) : null,
    ),
  );

  Widget _metricCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.grey200),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, style: GoogleFonts.inter(fontSize: 11, color: AppColors.grey500)),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.grey900),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── ABA 1: MINHAS OFERTAS ────────────────────────────────────────────────
  Widget _buildOffersTab() {
    final compact = MediaQuery.sizeOf(context).width <= 600;
    return FutureBuilder<Map<String, dynamic>>(
      future: _userOffers,
      builder: (context, snap) {
        final pending = _pending(snap);
        if (pending != null) return pending;
        final items = (snap.data?['items'] as List? ?? []).whereType<Map<String, dynamic>>().toList();
        if (items.isEmpty) {
          return _emptyTab('Você ainda não publicou nenhuma oferta de compra ou venda.', Icons.local_offer_outlined);
        }

        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: items.length,
          itemBuilder: (ctx, idx) {
            final o = items[idx];
            final isSell = o['type'] == 'sell';
            final price = o['price'] is num ? (o['price'] as num).toDouble() : 0.0;
            final freeShipping = o['freeShipping'] == true;
            final badgeLabel = compact
                ? (isSell ? 'VENDA' : 'COMPRA')
                : (isSell ? 'OFERTA DE VENDA' : 'OFERTA DE COMPRA');
            final productInfo = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  o['productName']?.toString() ?? 'Produto',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.grey900),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_offerStatus(o)} • ${o['condition'] ?? "Novo"} • ${freeShipping ? "Frete Grátis" : "Frete calculado no checkout"}',
                  maxLines: compact ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 12, color: AppColors.grey600),
                ),
              ],
            );
            final typeBadge = Container(
              padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 7, vertical: 4),
              decoration: BoxDecoration(
                color: isSell ? const Color(0xFF00A650).withValues(alpha: 0.12) : const Color(0xFF3483FA).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                badgeLabel,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: isSell ? const Color(0xFF00A650) : const Color(0xFF3483FA),
                ),
              ),
            );
            final priceText = Text(
              _currency.format(price),
              style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.grey900),
            );
            final deleteButton = _awaitingPurchase(o) ? IconButton(
              constraints: compact ? const BoxConstraints.tightFor(width: 36, height: 36) : null,
              padding: compact ? EdgeInsets.zero : null,
              icon: const Icon(Icons.shopping_cart_checkout, color: AppColors.primary),
              tooltip: 'Concluir compra',
              onPressed: () => _finishPurchase(o),
            ) : IconButton(
              constraints: compact ? const BoxConstraints.tightFor(width: 36, height: 36) : null,
              padding: compact ? EdgeInsets.zero : null,
              icon: const Icon(Icons.delete_outline, color: AppColors.error),
              tooltip: 'Cancelar oferta',
              onPressed: _offerOpen(o) ? () => _deleteOffer(o['id'], o['productId']) : null,
            );

            final thumbnail = ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: compact ? 56 : 68,
                height: compact ? 56 : 68,
                child: ProductImage(dataUrl: o['productImage']?.toString(), icon: Icons.inventory_2_outlined),
              ),
            );

            return InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _editOffer(o),
              child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: EdgeInsets.all(compact ? 12 : 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.grey200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  thumbnail,
                  SizedBox(width: compact ? 10 : 14),
                  Expanded(
                    child: compact
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(child: typeBadge),
                                  const Spacer(),
                                  priceText,
                                  const SizedBox(width: 2),
                                  deleteButton,
                                ],
                              ),
                              const SizedBox(height: 6),
                              productInfo,
                            ],
                          )
                        : Row(
                            children: [
                              typeBadge,
                              const SizedBox(width: 14),
                              Expanded(child: productInfo),
                              priceText,
                              const SizedBox(width: 16),
                              deleteButton,
                            ],
                          ),
                  ),
                ],
              ),
              ),
            );
          },
        );
      },
    );
  }

  // ── ABAS 2 E 3: COMPRAS E VENDAS ─────────────────────────────────────────
  Widget _buildOrdersTab({required bool sales}) => FutureBuilder<List<Map<String, dynamic>>>(
        future: sales ? _sales : _orders,
        builder: (context, snap) {
          final pending = _pending(snap);
          if (pending != null) return pending;
          final orders = snap.data ?? [];
          if (orders.isEmpty) {
            return sales
                ? _emptyTab(_noSales, Icons.storefront_outlined)
                : _emptyTab('Você ainda não realizou compras pelo sistema.', Icons.shopping_bag_outlined);
          }
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final order = orders[index];
              final items = orderItems(order);
              final date = asDate(order['createdAt']);
              return _tabCard(
                title: orderTitle(order),
                subtitle: orderStatusLabel(order),
                subtitleColor: orderStatusColor(order),
                detail: date == null ? null : _formatDate(date),
                price: formatMoney(sales && items.isNotEmpty ? items.first['unitPrice'] : order['total']),
                action: !sales && _canPay(order) ? 'Pagar agora' : null,
                onAction: () => _openOrder(order),
                onTap: () => _openOrder(order),
              );
            },
          );
        },
      );

  Widget _buildFavoritesTab() => FutureBuilder<List<Map<String, dynamic>>>(
        future: _favorites,
        builder: (context, snap) {
          final pending = _pending(snap);
          if (pending != null) return pending;
          final items = snap.data ?? [];
          if (items.isEmpty) return _emptyTab(_noFavorites, Icons.favorite_border);
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return _tabCard(
                image: item['image']?.toString(),
                title: '${item['name']}',
                subtitle: _favoriteSubtitle(item),
                price: formatMoney(item['price']),
                action: 'Remover',
                onAction: () => _removeFavorite('${item['id']}'),
                onTap: () => context.go('/buyer/product/${item['id']}'),
              );
            },
          );
        },
      );

  Widget _tabCard({
    required String title,
    required String subtitle,
    required String price,
    required VoidCallback onTap,
    Color? subtitleColor,
    String? detail,
    String? image,
    String? action,
    VoidCallback? onAction,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: AppColors.grey200),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  if (image != null) ...[
                    SizedBox.square(dimension: 56, child: ProductImage(dataUrl: image, icon: Icons.inventory_2_outlined)),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(subtitle, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: subtitleColor ?? AppColors.grey600)),
                        if (detail != null) Text(detail, style: GoogleFonts.inter(fontSize: 12, color: AppColors.grey600)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(price, style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700)),
                      if (action != null)
                        TextButton(
                          onPressed: onAction,
                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                          child: Text(action),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  // ── ABA 4: FATURAMENTO & SAQUE ───────────────────────────────────────────
  Widget _buildFinanceTab() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _finance,
      builder: (context, snap) {
        final pending = _pending(snap);
        if (pending != null) return pending;
        final data = snap.data ?? {};
        final fin = data['finance'] as Map<String, dynamic>? ?? {};
        final balance = NumberFormat().tryParse(fin['availableBalance']?.toString() ?? '0')?.toDouble() ?? (fin['availableBalance'] is num ? (fin['availableBalance'] as num).toDouble() : 0.0);
        final withdrawals = (data['withdrawals'] as List? ?? []).whereType<Map<String, dynamic>>().toList();

        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.grey200),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Saldo Disponível para Saque', style: GoogleFonts.inter(fontSize: 13, color: AppColors.grey600)),
                        const SizedBox(height: 4),
                        Text(
                          _currency.format(balance),
                          style: GoogleFonts.inter(fontSize: 26, fontWeight: FontWeight.w800, color: const Color(0xFF00A650)),
                        ),
                        if (asDouble(fin['blockedBalance']) > 0)
                          Text(
                            '${formatMoney(fin['blockedBalance'])} bloqueado por reclamação aberta',
                            style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.error),
                          ),
                        if (asDouble(fin['pendingBalance']) > 0)
                          Text(
                            '${formatMoney(fin['pendingBalance'])} a liberar, ${fin['payoutDays']} dias após o pagamento',
                            style: GoogleFonts.inter(fontSize: 12, color: AppColors.grey600),
                          ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: balance <= 0 ? null : () => _openWithdrawalDialog(balance),
                    icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                    label: Text(MediaQuery.sizeOf(context).width <= 600 ? 'Saque PIX' : 'Solicitar Saque PIX'),
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF00A650)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text('Histórico de Saques', style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.grey900)),
            const SizedBox(height: 12),
            if (withdrawals.isEmpty)
              _emptyTab('Nenhuma solicitação de saque realizada.', Icons.history)
            else
              ...withdrawals.map((w) {
                final amt = w['amount'] is num ? (w['amount'] as num).toDouble() : 0.0;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.grey200),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.pix_rounded, color: Color(0xFF00A650), size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Chave: ${w['pixKey']} (${w['pixType']})', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
                            Text(withdrawalStatusLabel(w['status']), style: GoogleFonts.inter(fontSize: 11, color: AppColors.grey600)),
                          ],
                        ),
                      ),
                      Text(_currency.format(amt), style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700)),
                    ],
                  ),
                );
              }),
          ],
        );
      },
    );
  }

  Widget _emptyTab(String message, IconData icon) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppColors.grey400, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: GoogleFonts.inter(color: AppColors.grey600, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

