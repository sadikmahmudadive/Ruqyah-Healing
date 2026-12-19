import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import 'floating_nav_bar.dart';
import 'navbar_icons.dart';

enum PractitionerTab { today, patients, schedule, profile }

/// The practitioner's bottom bar: the patient bar with its own destinations.
class PractitionerNavBar extends StatelessWidget {
  final PractitionerTab current;
  final ValueChanged<PractitionerTab> onSelected;

  const PractitionerNavBar({
    super.key,
    required this.current,
    required this.onSelected,
  });

  FloatingNavItem _item(
    BuildContext context,
    PractitionerTab tab,
    Widget Function(bool selected, Color color) icon,
  ) => FloatingNavItem(
    key: Key('nav_${tab.name}'),
    label: context.tr('prac_${tab.name}'),
    icon: icon,
  );

  @override
  Widget build(BuildContext context) => FloatingNavBar(
    selected: current.index,
    onSelected: (i) => onSelected(PractitionerTab.values[i]),
    items: [
      _item(
        context,
        PractitionerTab.today,
        (s, c) => HomeNavIcon(isSelected: s, color: c, size: 24),
      ),
      _item(
        context,
        PractitionerTab.patients,
        (s, c) => Icon(Icons.group_outlined, color: c, size: 25),
      ),
      _item(
        context,
        PractitionerTab.schedule,
        (s, c) => BookingsNavIcon(isSelected: s, color: c, size: 24),
      ),
      _item(
        context,
        PractitionerTab.profile,
        (s, c) => ProfileNavIcon(isSelected: s, color: c, size: 24),
      ),
    ],
  );
}
