import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../localization/app_localizations.dart';
import '../screens/emergency_ruqyah_screen.dart';
import '../theme/app_theme.dart';
import 'animations/page_transitions.dart';
import 'modern_card.dart';

/// Phone number of the help center, with country code (e.g. '+8801XXXXXXXXX').
/// Empty until the real number is known: the app then says calling is not
/// available instead of dialling a made-up number.
const String kHelpCenterPhone = '';

enum _EmergencyChoice { call, ruqyah }

/// Asks whether the user wants to call the help center or open Emergency
/// Ruqyah, then does it.
Future<void> showEmergencyChoice(
  BuildContext context, {
  String helpCenterPhone = kHelpCenterPhone,
  Future<bool> Function(Uri uri) launcher = launchUrl,
}) async {
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final unavailable = context.tr('help_center_unavailable');
  final callFailed = context.tr('call_failed');

  final choice = await showModalBottomSheet<_EmergencyChoice>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _EmergencyChoiceSheet(),
  );

  switch (choice) {
    case null:
      return;
    case _EmergencyChoice.ruqyah:
      navigator.push(AppPageRoute.sharedAxis(const EmergencyRuqyahScreen()));
    case _EmergencyChoice.call:
      if (helpCenterPhone.isEmpty) {
        messenger.showSnackBar(SnackBar(content: Text(unavailable)));
        return;
      }
      var started = false;
      try {
        started = await launcher(Uri(scheme: 'tel', path: helpCenterPhone));
      } catch (_) {
        started = false;
      }
      if (!started) {
        // Show the number so it can still be dialled by hand.
        messenger.showSnackBar(
          SnackBar(content: Text('$callFailed $helpCenterPhone')),
        );
      }
  }
}

class _EmergencyChoiceSheet extends StatelessWidget {
  const _EmergencyChoiceSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('emergency_choice_title'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            _ChoiceTile(
              icon: Icons.call_rounded,
              color: const Color(0xFFE53935),
              title: context.tr('emergency_call_center'),
              subtitle: context.tr('emergency_call_center_sub'),
              onTap: () => Navigator.of(context).pop(_EmergencyChoice.call),
            ),
            const SizedBox(height: 12),
            _ChoiceTile(
              icon: Icons.menu_book_rounded,
              color: AppColors.accentGold,
              title: context.tr('emergency_ruqyah'),
              subtitle: context.tr('emergency_ruqyah_sub'),
              onTap: () => Navigator.of(context).pop(_EmergencyChoice.ruqyah),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ChoiceTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ModernCard(
      onTap: onTap,
      pressedScale: 0.97,
      pressWash: true,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12.5, color: context.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
