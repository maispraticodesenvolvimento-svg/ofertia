import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/session_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/backend_status_banner.dart';
import '../../admin/widgets/admin_sidebar.dart';
import '../../admin/widgets/admin_top_bar.dart';
import '../../buyer/widgets/buyer_nav_bar.dart';
import '../../buyer/widgets/buyer_top_bar.dart';
import '../../buyer/widgets/buyer_mobile_bottom_bar.dart';
import '../../buyer/widgets/notification_bell.dart';
import '../../buyer/widgets/notifications_panel.dart';

class RootScreen extends StatelessWidget {
  final Widget child;

  const RootScreen({super.key, required this.child});

  bool _isAdminRoute(BuildContext context) {
    final location = GoRouterState.of(context).uri.toString();
    return location.startsWith('/admin');
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _isAdminRoute(context);
    final isWide = MediaQuery.of(context).size.width > 960;

    return Column(
      children: [
        const BackendStatusBanner(),
        Expanded(
          child: isAdmin
              ? _AdminLayout(child: child, isWide: isWide)
              : _BuyerLayout(child: child, isWide: isWide),
        ),
      ],
    );
  }
}

class _AdminLayout extends StatelessWidget {
  final Widget child;
  final bool isWide;

  const _AdminLayout({required this.child, required this.isWide});

  @override
  Widget build(BuildContext context) {
    if (isWide) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Row(
          children: [
            const AdminSidebar(),
            Expanded(
              child: Column(
                children: [
                  const AdminTopBar(),
                  Expanded(
                    child: child,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    } else {
      // Mobile admin
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: _MobileAdminAppBar(),
        drawer: const Drawer(child: AdminSidebar()),
        body: child,
        bottomNavigationBar: _AdminMobileBottomBar(),
      );
    }
  }
}

class _MobileAdminAppBar extends StatelessWidget implements PreferredSizeWidget {
  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.primary,
      leading: Builder(
        builder: (ctx) => IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () => Scaffold.of(ctx).openDrawer(),
        ),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ofertia',
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
      actions: [
        const NotificationBell(color: Colors.white, size: 24),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.primaryLight,
            child: ListenableBuilder(
              listenable: SessionService.instance,
              builder: (context, _) => Text(
                SessionService.instance.displayName.substring(0, 1).toUpperCase(),
                style: GoogleFonts.inter(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class _AdminMobileBottomBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.toString();
    int selectedIndex = 0;
    if (location.contains('/admin/dashboard')) selectedIndex = 0;
    if (location.contains('/admin/products')) selectedIndex = 1;

    return BottomNavigationBar(
      currentIndex: selectedIndex,
      selectedItemColor: AppColors.primary,
      unselectedItemColor: AppColors.grey500,
      type: BottomNavigationBarType.fixed,
      items: const [
        BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: 'Início'),
        BottomNavigationBarItem(icon: Icon(Icons.inventory_2_outlined), label: 'Produtos'),
        BottomNavigationBarItem(icon: Icon(Icons.people_outline), label: 'Usuários'),
        BottomNavigationBarItem(icon: Icon(Icons.more_horiz), label: 'Mais'),
      ],
      onTap: (i) {
        final routes = ['/admin/dashboard', '/admin/products', '/admin/clients', '/admin/orders'];
        context.go(routes[i]);
      },
    );
  }
}

class _BuyerLayout extends StatelessWidget {
  final Widget child;
  final bool isWide;

  const _BuyerLayout({required this.child, required this.isWide});

  @override
  Widget build(BuildContext context) {
    if (isWide) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          children: [
            const BuyerTopBar(),
            const BuyerNavBar(),
            Expanded(child: child),
          ],
        ),
      );
    } else {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          children: [
            _MobileBuyerAppBar(compact: MediaQuery.sizeOf(context).width <= 600),
            Expanded(child: child),
          ],
        ),
        bottomNavigationBar: const BuyerMobileBottomBar(),
      );
    }
  }
}

class _MobileBuyerAppBar extends StatefulWidget {
  const _MobileBuyerAppBar({required this.compact});

  final bool compact;

  @override
  State<_MobileBuyerAppBar> createState() => _MobileBuyerAppBarState();
}

class _MobileBuyerAppBarState extends State<_MobileBuyerAppBar> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _search(String value) {
    final query = value.trim();
    context.go(query.isEmpty
        ? '/buyer/products'
        : '/buyer/products?q=${Uri.encodeQueryComponent(query)}');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SessionService.instance,
      builder: (context, _) {
        final session = SessionService.instance;
        final isAuth = session.isAuthenticated;

        if (widget.compact) {
          return Container(
            padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
            color: AppColors.primary,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
              child: Row(
                children: [
                  Text(
                    'Ofertia',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: TextField(
                        controller: _searchController,
                        textAlignVertical: TextAlignVertical.center,
                        textInputAction: TextInputAction.search,
                        onSubmitted: _search,
                        decoration: InputDecoration(
                          hintText: 'O que você está procurando?',
                          hintStyle: GoogleFonts.inter(color: AppColors.grey500, fontSize: 11),
                          prefixIcon: IconButton(
                            onPressed: () => _search(_searchController.text),
                            icon: const Icon(Icons.search, color: AppColors.grey500, size: 17),
                          ),
                          suffixIcon: const Icon(Icons.qr_code_scanner, color: AppColors.grey500, size: 17),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.only(left: 8),
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 40),
                    onPressed: () => NotificationsPanel.show(context),
                    icon: const NotificationBadgeIcon(color: Colors.white, size: 24),
                  ),
                ],
              ),
            ),
          );
        }

        final greeting = session.displayName;

        return Container(
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top,
          ),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.primaryDark, AppColors.primary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    InkWell(
                      onTap: () {
                        if (isAuth) {
                          context.go('/buyer/account');
                        } else {
                          final current = GoRouterState.of(context).uri.toString();
                          context.push('/login?redirect=${Uri.encodeComponent(current)}');
                        }
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ofertia',
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Row(children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: Colors.white24,
                              backgroundImage: session.currentUser?['profilePhoto'] is String && (session.currentUser!['profilePhoto'] as String).contains(',')
                                  ? MemoryImage(base64Decode((session.currentUser!['profilePhoto'] as String).split(',').last))
                                  : null,
                              child: session.currentUser?['profilePhoto'] is String && (session.currentUser!['profilePhoto'] as String).contains(',')
                                  ? null
                                  : const Icon(Icons.person_outline, color: Colors.white, size: 16),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isAuth ? 'Olá, $greeting' : 'Olá, Visitante (Entrar)',
                              style: GoogleFonts.inter(color: Colors.white.withValues(alpha: 0.9), fontSize: 14, fontWeight: FontWeight.w500),
                            ),
                          ]),
                          Text(
                            'Boas compras, um dia incrível para você!',
                            style: GoogleFonts.inter(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => NotificationsPanel.show(context),
                      child: const NotificationBadgeIcon(color: Colors.white, size: 26),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _search,
                    decoration: InputDecoration(
                      hintText: 'O que você está procurando?',
                      hintStyle: GoogleFonts.inter(color: AppColors.grey500, fontSize: 14),
                      prefixIcon: IconButton(
                        onPressed: () => _search(_searchController.text),
                        icon: const Icon(Icons.search, color: AppColors.grey500),
                      ),
                      suffixIcon: const Icon(Icons.qr_code_scanner, color: AppColors.grey500),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        );
      },
    );
  }
}
