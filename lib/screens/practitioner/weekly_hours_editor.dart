import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/booking_service.dart';
import '../../services/practitioner_listing.dart';
import '../../theme/app_theme.dart';
import '../../widgets/animations/animations.dart';
import '../../widgets/modern_card.dart';

/// The times a practitioner can offer. Fixed choices, so a slot is always valid.
const kSlotChoices = [
  '9:00 AM',
  '10:30 AM',
  '12:30 PM',
  '3:00 PM',
  '4:30 PM',
  '6:00 PM',
];

/// A card for each weekday with its times in a three-column grid. A day with
/// no time left has no entry.
class WeeklyHoursEditor extends StatelessWidget {
  final Map<String, List<String>> value;
  final ValueChanged<Map<String, List<String>>> onChanged;

  const WeeklyHoursEditor({
    super.key,
    required this.value,
    required this.onChanged,
  });

  static int _byTime(String a, String b) {
    final anchor = DateTime(2000);
    return slotTime(anchor, a).compareTo(slotTime(anchor, b));
  }

  void _toggle(String day, String slot) {
    HapticFeedback.selectionClick();
    final current = [...(value[day] ?? const <String>[])];
    current.contains(slot) ? current.remove(slot) : current.add(slot);
    current.sort(_byTime);
    final next = {...value};
    if (current.isEmpty) {
      next.remove(day);
    } else {
      next[day] = current;
    }
    onChanged(next);
  }

  Widget _slot(BuildContext context, String day, String slot, double width) {
    final on = value[day]?.contains(slot) ?? false;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        key: Key('slot_${day}_$slot'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _toggle(day, slot),
        child: AnimatedContainer(
          duration: AppMotion.base,
          curve: AppMotion.standard,
          width: width,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? context.selectedFill(onCard: true) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: on
                  ? AppColors.primaryGreen
                  : context.textSecondary.withValues(alpha: 0.28),
              width: on ? 1.5 : 1,
            ),
          ),
          child: Text(
            slot,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 13,
              fontWeight: on ? FontWeight.w700 : FontWeight.w600,
              color: on ? AppColors.primaryGreen : context.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final day in kWeekdays)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ModernCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    day,
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w800,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (context, box) {
                      final width = (box.maxWidth - 16) / 3;
                      // Slots the editor does not offer (set by an admin) stay.
                      final slots = {
                        ...kSlotChoices,
                        ...?value[day],
                      }.where(isValidSlot).toList()..sort(_byTime);
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in slots) _slot(context, day, s, width),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
