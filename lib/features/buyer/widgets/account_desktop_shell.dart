import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/services/session_service.dart';
import '../../../core/theme/app_theme.dart';
import 'notifications_panel.dart';

/// Mesmo limite usado pelo RootScreen para trocar para o layout de desktop.
bool isAccountDesktop(BuildContext context) => MediaQuery.sizeOf(context).width > 960;

/// Encerra a sessão e volta ao início.
Future<void> signOut(BuildContext context) async {
  final router = GoRouter.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await SessionService.instance.signOut();
    router.go('/buyer/home');
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text('Não foi possível sair: $error'), backgroundColor: AppColors.error));
  }
}

/// Estrutura da conta em telas grandes: barra lateral + conteúdo em página inteira.
class AccountDesktopShell extends StatefulWidget {
  const AccountDesktopShell({super.key, required this.selectedTab, required this.child, this.onSelect});

  /// null = perfil; 0 = ofertas; 1 = compras; 2 = vendas; 3 = faturamento; 4 = favoritos.
  final int? selectedTab;
  final ValueChanged<int?>? onSelect;
  final Widget child;

  @override
  State<AccountDesktopShell> createState() => _AccountDesktopShellState();
}

class _AccountDesktopShellState extends State<AccountDesktopShell> {
  static const _sections = <({int? tab, String label, IconData icon})>[
    (tab: null, label: 'Meu perfil', icon: Icons.person_outline),
    (tab: 1, label: 'Compras', icon: Icons.shopping_bag_outlined),
    (tab: 2, label: 'Vendas', icon: Icons.storefront_outlined),
    (tab: 4, label: 'Favoritos', icon: Icons.favorite_border),
    (tab: 0, label: 'Minhas ofertas', icon: Icons.local_offer_outlined),
    (tab: 3, label: 'Faturamento', icon: Icons.payments_outlined),
  ];

  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            width: _expanded ? 220 : 58,
            decoration: const BoxDecoration(
              color: Color(0xFFF5F5F5),
              border: Border(right: BorderSide(color: AppColors.grey200)),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    _item(
                      label: _expanded ? 'Recolher menu' : 'Expandir menu',
                      icon: Icons.menu,
                      highlighted: true,
                      onTap: () => setState(() => _expanded = !_expanded),
                    ),
                    const SizedBox(height: 12),
                    for (final section in _sections)
                      _item(
                        label: section.label,
                        icon: section.icon,
                        highlighted: widget.selectedTab == section.tab,
                        selected: widget.selectedTab == section.tab,
                        onTap: widget.onSelect == null ? null : () => widget.onSelect!(section.tab),
                      ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Divider(height: 1, color: AppColors.grey300),
                    ),
                    _item(
                      label: 'Notificações',
                      icon: Icons.notifications_outlined,
                      onTap: () => NotificationsPanel.show(context),
                    ),
                    _item(label: 'Início', icon: Icons.home_outlined, onTap: () => context.go('/buyer/home')),
                    _item(label: 'Buscar produtos', icon: Icons.search, onTap: () => context.go('/buyer/products')),
                    _item(label: 'Sair da conta', icon: Icons.logout, onTap: () => signOut(context)),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 40, 28, 0),
              child: widget.child,
            ),
          ),
        ],
      ),
    );
  }

  Widget _item({
    required String label,
    required IconData icon,
    required VoidCallback? onTap,
    bool highlighted = false,
    bool selected = false,
  }) {
    final color = highlighted ? AppColors.primary : AppColors.grey600;
    return Tooltip(
      message: _expanded ? '' : label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 48,
            color: selected ? AppColors.primary.withValues(alpha: 0.08) : null,
            child: Row(
              children: [
                // Largura recolhida menos a borda: o ícone não se move ao expandir.
                SizedBox(width: 57, child: Icon(icon, size: 23, color: color)),
                if (_expanded)
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: color,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AccountPageTitle extends StatelessWidget {
  const AccountPageTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(
          text,
          style: GoogleFonts.inter(fontSize: 23, fontWeight: FontWeight.w700, color: AppColors.grey900),
        ),
      );
}

/// Linhas vazias exibidas enquanto os dados chegam. Estático de propósito: custo mínimo.
class AccountSkeleton extends StatelessWidget {
  const AccountSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget bar(double width, double height) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(color: AppColors.grey100, borderRadius: BorderRadius.circular(6)),
        );
    return Semantics(
      label: 'Carregando',
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 3,
        itemBuilder: (_, _) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              bar(80, 80),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [bar(280, 14), const SizedBox(height: 10), bar(160, 11)],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Exibido pelo AuthGuard enquanto a sessão é conferida: a página abre na hora, sem dados.
class AccountPlaceholder extends StatelessWidget {
  const AccountPlaceholder({super.key, this.selectedTab});

  final int? selectedTab;

  @override
  Widget build(BuildContext context) {
    if (!isAccountDesktop(context)) {
      return const ColoredBox(
        color: AppColors.background,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return AccountDesktopShell(selectedTab: selectedTab, child: const AccountSkeleton());
  }
}
