import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/services/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/complete_profile_dialog.dart';
import '../../../core/widgets/product_image.dart';
import '../widgets/offer_editor_dialog.dart';

class BuyerUserHubScreen extends StatefulWidget {
  const BuyerUserHubScreen({super.key, this.initialTab, this.onTabSelectionChanged});

  final int? initialTab;
  final ValueChanged<bool>? onTabSelectionChanged;

  @override
  State<BuyerUserHubScreen> createState() => _BuyerUserHubScreenState();
}

class _BuyerUserHubScreenState extends State<BuyerUserHubScreen> {
  int? _selectedTab;
  final _api = ApiClient();
  final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  late Future<Map<String, dynamic>> _userOffers;
  late Future<Map<String, dynamic>> _finance;
  late Future<List<Map<String, dynamic>>> _orders;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab == null ? null : widget.initialTab!.clamp(0, 3).toInt();
    _refresh();
  }

  void _refresh() {
    setState(() {
      _userOffers = _api.getUserOffers();
      _finance = _api.getUserFinance();
      _orders = _api.getOrders();
    });
  }

  void _selectTab(int? index) {
    setState(() => _selectedTab = index);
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
      child: FutureBuilder<Map<String, dynamic>>(
          future: _finance,
          builder: (context, snap) {
            final fin = snap.data?['finance'] as Map<String, dynamic>? ?? {};
            final balance = NumberFormat().tryParse(fin['availableBalance']?.toString() ?? '0')?.toDouble() ?? (fin['availableBalance'] is num ? (fin['availableBalance'] as num).toDouble() : 0.0);
            final totalSold = NumberFormat().tryParse(fin['totalSold']?.toString() ?? '0')?.toDouble() ?? (fin['totalSold'] is num ? (fin['totalSold'] as num).toDouble() : 0.0);
            final salesCount = fin['salesCount'] ?? 0;
            final activeCount = fin['activeOffersCount'] ?? 0;

            return GridView.count(
              crossAxisCount: wide ? 4 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: wide ? 2.1 : 1.7,
              children: [
                _metricCard('Saldo Disponível', _currency.format(balance), Icons.account_balance_wallet_outlined, const Color(0xFF00A650)),
                _metricCard('Total Faturado', _currency.format(totalSold), Icons.trending_up, const Color(0xFF3483FA)),
                _metricCard('Vendas Realizadas', '$salesCount pedido(s)', Icons.shopping_bag_outlined, const Color(0xFF8338EC)),
                _metricCard('Ofertas Ativas', '$activeCount oferta(s)', Icons.local_offer_outlined, const Color(0xFFFF006E)),
              ],
            );
          },
        ),
    );
  }

  Widget _buildTabNavigation(bool wide, {required bool fullWidth}) {
    const tabs = [
      (label: 'Ofertas', icon: Icons.local_offer_outlined),
      (label: 'Compras', icon: Icons.shopping_cart_outlined),
      (label: 'Vendas', icon: Icons.storefront_outlined),
      (label: 'Faturamento', icon: Icons.payments_outlined),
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
        1 => _buildPurchasesTab(),
        2 => _buildSalesTab(),
        3 => _buildFinanceTab(),
        _ => const SizedBox.shrink(),
      };

  Widget _profileStatus(bool complete) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: (complete ? const Color(0xFF00A650) : const Color(0xFFFFB703)).withValues(alpha: 0.25), borderRadius: BorderRadius.circular(6)),
    child: Text(complete ? 'Cadastro Completo' : 'Cadastro Incompleto', style: GoogleFonts.inter(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
  );

  Widget _profileAvatar(String? dataUrl) => GestureDetector(
    onTap: _chooseProfilePhoto,
    child: CircleAvatar(
      radius: 30,
      backgroundColor: Colors.white.withValues(alpha: 0.2),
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
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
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
                  'Condição: ${o['condition'] ?? "Novo"} • ${freeShipping ? "Frete Grátis" : "Frete calculado no checkout"}',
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
            final deleteButton = IconButton(
              constraints: compact ? const BoxConstraints.tightFor(width: 36, height: 36) : null,
              padding: compact ? EdgeInsets.zero : null,
              icon: const Icon(Icons.delete_outline, color: AppColors.error),
              tooltip: 'Cancelar oferta',
              onPressed: () => _deleteOffer(o['id'], o['productId']),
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
              onTap: () async {
                final changed = await OfferEditorDialog.show(context, o, onGoToProduct: o['productId'] == null ? null : () => context.go('/buyer/product/${o['productId']}'));
                if (changed && mounted) _refresh();
              },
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

  // ── ABA 2: VER COMPRAS ───────────────────────────────────────────────────
  Widget _buildPurchasesTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _orders,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final orders = snap.data ?? [];
        if (orders.isEmpty) {
          return _emptyTab('Você ainda não realizou compras pelo sistema.', Icons.shopping_bag_outlined);
        }

        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: orders.length,
          itemBuilder: (ctx, idx) {
            final order = orders[idx];
            final price = order['total'] is num ? (order['total'] as num).toDouble() : (order['price'] is num ? (order['price'] as num).toDouble() : 0.0);

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.grey200),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline, color: Color(0xFF00A650), size: 24),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Pedido #${order['id'] ?? idx + 1}', style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700)),
                        Text('Status: ${order['status'] ?? "Confirmado"}', style: GoogleFonts.inter(fontSize: 12, color: AppColors.grey600)),
                      ],
                    ),
                  ),
                  Text(_currency.format(price), style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w700)),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ── ABA 3: VER VENDAS ────────────────────────────────────────────────────
  Widget _buildSalesTab() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _finance,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        return _emptyTab('Nenhuma venda concluída até o momento. Suas ofertas ativas aparecem na aba "Minhas Ofertas".', Icons.storefront_outlined);
      },
    );
  }

  // ── ABA 4: FATURAMENTO & SAQUE ───────────────────────────────────────────
  Widget _buildFinanceTab() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _finance,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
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
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _openWithdrawalDialog(balance),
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
                            Text('Status: ${w['status'] == "pending" ? "Em processamento" : w['status']}', style: GoogleFonts.inter(fontSize: 11, color: AppColors.grey600)),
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

