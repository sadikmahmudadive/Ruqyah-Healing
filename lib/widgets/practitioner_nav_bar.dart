import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_localizations.dart';
import '../theme/app_theme.dart';
import 'animations/animations.dart';

enum PractitionerTab { today, patients, schedule, profile }

/// The practitioner's floating bottom bar; same look as the patient bar.
class PractitionerNavBar extends StatelessWidget {
  final PractitionerTab current;
  final ValueChanged<PractitionerTab> onSelected;

  const PractitionerNavBar({
    super.key,
    required this.current,
    required this.onSelected,
  });

  static const _active = Color(0xFF0B4632);

  @override
  Widget build(BuildContext context) {
    final dark = context.isDarkMode;
    final bg = dark
        ? const Color(0xFF081C15).withValues(alpha: 0.78)
        : Colors.white.withValues(alpha: 0.72);
    final border = dark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.70);
    final items = <(PractitionerTab, IconData, String)>[
      (PractitionerTab.today, Icons.today_rounded, context.tr('prac_today')),
      (
        PractitionerTab.patients,
        Icons.groups_rounded,
        context.tr('prac_patients'),
      ),
      (
        PractitionerTab.schedule,
        Icons.event_note_rounded,
        context.tr('prac_schedule'),
      ),
      (
        PractitionerTab.profile,
        Icons.person_rounded,
        context.tr('prac_profile'),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.only(left: 14, right: 14, bottom: 20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: Container(
            height: 72,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: border, width: dark ? 1.0 : 1.5),
              boxShadow: AppElevation.floating,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final (tab, icon, label) in items)
                  _Item(
                    icon: icon,
                    label: label,
                    selected: tab == current,
                    inactive: dark
                        ? const Color(0xFFCAD6D0)
                        : const Color(0xFF0B4632),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onSelected(tab);
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color inactive;
  final VoidCallback onTap;

  const _Item({
    required this.icon,
    required this.label,
    required this.selected,
    required this.inactive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.base,
          curve: AppMotion.smooth,
          padding: EdgeInsets.symmetric(
            horizontal: selected ? 16 : 12,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: selected ? PractitionerNavBar._active : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 24, color: selected ? Colors.white : inactive),
              if (selected) ...[
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
