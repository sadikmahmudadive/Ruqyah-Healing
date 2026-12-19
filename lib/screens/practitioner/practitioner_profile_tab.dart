import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_localizations.dart';
import '../../models/therapist_model.dart';
import '../../services/app_role.dart';
import '../../services/practitioner_listing.dart';
import '../../services/symptom_journal.dart';
import '../../theme/app_theme.dart';
import '../../widgets/modern_card.dart';
import '../../widgets/skeletons.dart';
import '../tabs/profile_tab.dart' show confirmAndLogout, kLogoutRed;
import 'listing_setup_screen.dart';
import 'listing_status.dart';
import 'practitioner_ui.dart';

/// A practitioner's own profile: listing and its approval, the code patients
/// use to share journals, the switch to the patient view, and logout.
class PractitionerProfileTab extends StatelessWidget {
  final JournalUser me;
  final ListingRepository listings;
  final JournalRepository journal;

  const PractitionerProfileTab({
    super.key,
    required this.me,
    required this.listings,
    required this.journal,
  });

  void openSetup(BuildContext context, TherapistModel? existing) =>
      openListingSetup(context, me, listings, existing);

  Widget _tile(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap, {
    Color? color,
  }) => ModernCard(
    onTap: onTap,
    child: Row(
      children: [
        Icon(icon, color: color ?? context.textSecondary),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: color ?? context.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return PractitionerPage(
      header: PractitionerHeader(
        eyebrow: roleLabel(me.role),
        title: me.name,
        leading: PersonAvatar(me.name, size: 56, onHeader: true),
      ),
      children: [
        StreamBuilder<TherapistModel?>(
          stream: listings.watch(me.uid),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SkeletonList(count: 1);
            }
            final listing = snapshot.data;
            return Column(
              children: [
                ListingStatusCard(
                  listing: listing,
                  onSetUp: () => openSetup(context, null),
                ),
                if (listing != null) ...[
                  const SizedBox(height: 12),
                  _tile(
                    context,
                    Icons.edit_outlined,
                    context.tr('prac_edit_listing'),
                    () => openSetup(context, listing),
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        FutureBuilder<String>(
          future: journal.shareCode(me),
          builder: (context, snapshot) {
            final code = snapshot.data;
            if (code == null) {
              return snapshot.connectionState == ConnectionState.waiting
                  ? const SkeletonList(count: 1)
                  : const SizedBox.shrink();
            }
            return ModernCard(
              onTap: () {
                Clipboard.setData(ClipboardData(text: code));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.tr('prac_code_copied'))),
                );
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('prac_my_code'),
                    style: TextStyle(color: context.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    code,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 3,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.tr('prac_code_hint'),
                    style: TextStyle(color: context.textSecondary),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        _tile(
          context,
          Icons.swap_horiz_rounded,
          context.tr('prac_view_as_patient'),
          // MainNavigationShell listens to this and swaps the tabs.
          () => viewAsPatient.value = true,
        ),
        const SizedBox(height: 12),
        _tile(
          context,
          Icons.logout_rounded,
          context.tr('logout'),
          () => confirmAndLogout(context),
          color: kLogoutRed,
        ),
      ],
    );
  }
}
