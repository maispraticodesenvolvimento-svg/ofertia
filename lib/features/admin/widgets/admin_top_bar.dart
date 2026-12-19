import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/services/session_service.dart';
import '../../buyer/widgets/notification_bell.dart';

class AdminTopBar extends StatelessWidget {
  const AdminTopBar({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: SessionService.instance,
        builder: (context, _) => _bar(context),
      );

  Widget _bar(BuildContext context) {
    final name = SessionService.instance.displayName;
    final initials = name.substring(0, name.length > 1 ? 2 : 1).toUpperCase();
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.grey200)),
      ),
      child: Row(
        children: [
          // Search
          Expanded(
            child: Container(
              height: 36,
              constraints: const BoxConstraints(maxWidth: 440),
              decoration: BoxDecoration(
                color: AppColors.grey100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                textInputAction: TextInputAction.search,
                onSubmitted: (value) {
                  final query = value.trim();
                  if (query.isNotEmpty) context.go('/admin/search?q=${Uri.encodeQueryComponent(query)}');
                },
                textAlignVertical: TextAlignVertical.center,
                decoration: InputDecoration(
                  hintText: 'Buscar produtos, usuários, pedidos...',
                  hintStyle: GoogleFonts.inter(
                    color: AppColors.grey400,
                    fontSize: 13,
                  ),
                  prefixIcon: const Icon(Icons.search, color: AppColors.grey400, size: 18),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          // Switch to buyer
          OutlinedButton.icon(
            onPressed: () => context.go('/buyer/home'),
            icon: const Icon(Icons.storefront_outlined, size: 16),
            label: Text('Ver loja', style: GoogleFonts.inter(fontSize: 12)),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primaryBorder),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(width: 16),
          // Bell with badge
          const NotificationBell(color: AppColors.grey600, size: 24),
          const SizedBox(width: 8),
          // User avatar
          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: AppColors.primary,
                  child: Text(initials,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.grey800,
                    ),
                  ),
                  Text('Administrador',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: AppColors.grey500,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 6),
              const Icon(Icons.keyboard_arrow_down, color: AppColors.grey500, size: 16),
            ],
          ),
        ],
      ),
    );
  }
}
