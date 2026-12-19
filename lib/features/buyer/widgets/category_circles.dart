import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/category_icons.dart';

/// Categorias em círculos, com rolagem horizontal, para a tela inicial do celular.
class CategoryCircles extends StatelessWidget {
  const CategoryCircles({super.key, required this.categories});

  final List<Map<String, dynamic>> categories;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final category in categories) _circle(context, category)],
        ),
      );

  Widget _circle(BuildContext context, Map<String, dynamic> category) {
    final name = category['name']?.toString() ?? '';
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.go('/buyer/products?category=${Uri.encodeComponent(name)}'),
      child: SizedBox(
        width: 76,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
          child: Column(children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 4, offset: Offset(0, 1))],
              ),
              child: Icon(CategoryIcons.getIcon(category['icon']?.toString()), color: AppColors.primary, size: 26),
            ),
            const SizedBox(height: 6),
            Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 11, height: 1.2, color: AppColors.grey700),
            ),
          ]),
        ),
      ),
    );
  }
}
