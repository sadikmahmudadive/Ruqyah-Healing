import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'animations/animations.dart';

/// One destination of a [FloatingNavBar].
class FloatingNavItem {
  final Key? key;
  final String label;
  final Widget Function(bool selected, Color color) icon;

  const FloatingNavItem({this.key, required this.label, required this.icon});
}

/// The app's frosted floating bottom bar, shared by the patient and the
/// practitioner shells. The selected item grows into a green pill with its
/// label.
class FloatingNavBar extends StatelessWidget {
  final List<FloatingNavItem> items;
  final int selected;
  final ValueChanged<int> onSelected;

  static const Color activeColor = Color(0xFF1F4D2E);

  const FloatingNavBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final navBgColor = isDark
        ? const Color(0xFF081C15).withValues(alpha: 0.78)
        : Colors.white.withValues(alpha: 0.72);
    final navBorderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.70);

    return Padding(
      padding: const EdgeInsets.only(left: 14, right: 14, bottom: 20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: AnimatedContainer(
            duration: AppMotion.base,
            height: 72,
            decoration: BoxDecoration(
              color: navBgColor,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: navBorderColor,
                width: isDark ? 1.0 : 1.5,
              ),
              boxShadow: AppElevation.floating,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  for (var i = 0; i < items.length; i++) _item(context, i),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, int index) {
    final item = items[index];
    final isSelected = selected == index;
    final inactive = context.isDarkMode ? const Color(0xFFCAD6D0) : activeColor;

    return GestureDetector(
      key: item.key,
      onTap: () {
        HapticFeedback.selectionClick();
        onSelected(index);
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        // Must NOT overshoot: this container animates a BoxShadow, and an
        // overshooting curve drives blurRadius negative (assertion crash).
        curve: AppMotion.standard,
        height: 48,
        padding: EdgeInsets.symmetric(horizontal: isSelected ? 14 : 8),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: activeColor.withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Icon with a small bounce when it becomes selected
            AnimatedScale(
              duration: const Duration(milliseconds: 350),
              curve: AppMotion.expressive,
              scale: isSelected ? 1.0 : 0.95,
              child: item.icon(
                isSelected,
                isSelected ? Colors.white : inactive,
              ),
            ),
            // Label grows in / out instead of jumping
            AnimatedSize(
              duration: const Duration(milliseconds: 320),
              curve: AppMotion.smooth,
              child: isSelected
                  ? Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        item.label,
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
