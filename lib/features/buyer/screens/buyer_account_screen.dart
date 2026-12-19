import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../widgets/account_desktop_shell.dart';
import 'buyer_user_hub_screen.dart';

class BuyerAccountScreen extends StatefulWidget {
  const BuyerAccountScreen({super.key});

  @override
  State<BuyerAccountScreen> createState() => _BuyerAccountScreenState();
}

class _BuyerAccountScreenState extends State<BuyerAccountScreen> {
  bool _tabSelected = false;

  void _handleTabSelection(bool selected) {
    if (!mounted || _tabSelected == selected) return;
    setState(() => _tabSelected = selected);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 900;

    return Column(
      children: [
        // No desktop a barra lateral e o título da seção substituem este cabeçalho.
        if (!isAccountDesktop(context)) AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) => SizeTransition(
            sizeFactor: animation,
            axisAlignment: -1,
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: _tabSelected
              ? const SizedBox.shrink(key: ValueKey('hidden-account-heading'))
              : Padding(
                  key: const ValueKey('account-heading'),
                  padding: EdgeInsets.fromLTRB(wide ? 32 : 16, 8, wide ? 32 : 16, 0),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Voltar ao início',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => context.go('/buyer/home'),
                        icon: const Icon(Icons.arrow_back, color: AppColors.grey800),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Minha Conta',
                        style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.grey900),
                      ),
                    ],
                  ),
                ),
        ),
        Expanded(key: const ValueKey('account-hub'), child: BuyerUserHubScreen(onTabSelectionChanged: _handleTabSelection)),
      ],
    );
  }
}
