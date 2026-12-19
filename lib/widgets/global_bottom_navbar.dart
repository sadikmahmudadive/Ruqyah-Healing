import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import 'floating_nav_bar.dart';
import 'navbar_icons.dart';

enum NavigationTab { home, services, bookings, learn, profile }

/// The patient's bottom bar.
class GlobalBottomNavBar extends StatelessWidget {
  final NavigationTab currentTab;
  final ValueChanged<NavigationTab> onTabSelected;

  static const Color activeColor = FloatingNavBar.activeColor;

  const GlobalBottomNavBar({
    super.key,
    required this.currentTab,
    required this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) {
    return FloatingNavBar(
      selected: currentTab.index,
      onSelected: (i) => onTabSelected(NavigationTab.values[i]),
      items: [
        FloatingNavItem(
          label: context.tr('home'),
          icon: (selected, color) =>
              HomeNavIcon(isSelected: selected, color: color, size: 24),
        ),
        FloatingNavItem(
          label: context.tr('services'),
          icon: (selected, color) =>
              ServicesNavIcon(isSelected: selected, color: color, size: 24),
        ),
        FloatingNavItem(
          label: context.tr('bookings'),
          icon: (selected, color) =>
              BookingsNavIcon(isSelected: selected, color: color, size: 24),
        ),
        FloatingNavItem(
          label: context.tr('learn'),
          icon: (selected, color) =>
              LearnNavIcon(isSelected: selected, color: color, size: 24),
        ),
        FloatingNavItem(
          label: context.tr('profile'),
          icon: (selected, color) =>
              ProfileNavIcon(isSelected: selected, color: color, size: 24),
        ),
      ],
    );
  }
}
