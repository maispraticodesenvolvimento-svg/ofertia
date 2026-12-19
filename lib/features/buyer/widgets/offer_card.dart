import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/reputation.dart';

/// Card de uma oferta na página do produto. O card inteiro dispara [onTap].
class OfferCard extends StatelessWidget {
  const OfferCard({
    super.key,
    required this.userName,
    required this.price,
    required this.actionLabel,
    required this.color,
    required this.onTap,
    this.note,
    this.details,
    this.reputation,
  });

  final String userName;
  final String price;
  final String actionLabel;
  final Color color;
  final VoidCallback onTap;
  final String? note;
  final Widget? details;

  /// Nota de quem publicou a oferta e, nas vendas, o total vendido.
  final Map<String, dynamic>? reputation;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: color.withValues(alpha: 0.28)),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            hoverColor: color.withValues(alpha: 0.06),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.person_outline, size: 15, color: AppColors.grey500),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(userName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.grey900)),
                      ),
                    ]),
                    if (reputation != null) ...[const SizedBox(height: 3), ReputationLabel(reputation: reputation!)],
                    if (note != null)
                      Text(note!, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
                    if (details != null) ...[const SizedBox(height: 4), details!],
                  ]),
                ),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(price, style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
                  const SizedBox(height: 2),
                  Text(actionLabel, style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
                ]),
                Icon(Icons.chevron_right, size: 20, color: color),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
