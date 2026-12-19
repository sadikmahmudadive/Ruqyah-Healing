import 'package:flutter/material.dart';

import '../../localization/app_localizations.dart';
import '../../models/therapist_model.dart';
import '../../theme/app_theme.dart';
import '../../widgets/modern_card.dart';

/// Where a practitioner's listing stands: not made yet, waiting for an admin,
/// or approved.
class ListingStatusCard extends StatelessWidget {
  final TherapistModel? listing;
  final VoidCallback onSetUp;

  const ListingStatusCard({
    super.key,
    required this.listing,
    required this.onSetUp,
  });

  @override
  Widget build(BuildContext context) {
    final l = listing;
    final green = context.isDarkMode
        ? const Color(0xFF81C784)
        : AppColors.primaryGreen;
    final (
      IconData icon,
      Color color,
      String text,
    ) = switch (l?.verifiedStatus) {
      null => (
        Icons.storefront_outlined,
        green,
        context.tr('prac_setup_listing'),
      ),
      'pending' => (
        Icons.hourglass_top_rounded,
        const Color(0xFF9A6A07),
        context.tr('prac_waiting_approval'),
      ),
      'verified_gold' => (
        Icons.workspace_premium_rounded,
        const Color(0xFFC9A24B),
        context.tr('prac_verified_gold'),
      ),
      _ => (Icons.verified_rounded, green, context.tr('prac_verified')),
    };
    return ModernCard(
      onTap: l == null ? onSetUp : null,
      child: Row(
        children: [
          Icon(icon, color: color, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
          ),
          if (l == null)
            Icon(Icons.chevron_right_rounded, color: context.textSecondary),
        ],
      ),
    );
  }
}
