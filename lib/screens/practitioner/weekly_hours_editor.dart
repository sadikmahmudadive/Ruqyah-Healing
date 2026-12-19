import 'package:flutter/material.dart';

import '../../services/booking_service.dart';
import '../../services/practitioner_listing.dart';
import '../../theme/app_theme.dart';

/// The times a practitioner can offer. Fixed choices, so a slot is always valid.
const kSlotChoices = [
  '9:00 AM',
  '10:30 AM',
  '12:30 PM',
  '3:00 PM',
  '4:30 PM',
  '6:00 PM',
];

/// Toggle chips for each weekday. A day with no slot left has no entry.
class WeeklyHoursEditor extends StatelessWidget {
  final Map<String, List<String>> value;
  final ValueChanged<Map<String, List<String>>> onChanged;

  const WeeklyHoursEditor({
    super.key,
    required this.value,
    required this.onChanged,
  });

  void _toggle(String day, String slot) {
    final current = [...(value[day] ?? const <String>[])];
    current.contains(slot) ? current.remove(slot) : current.add(slot);
    final anchor = DateTime(2000);
    current.sort((a, b) => slotTime(anchor, a).compareTo(slotTime(anchor, b)));
    final next = {...value};
    if (current.isEmpty) {
      next.remove(day);
    } else {
      next[day] = current;
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final anchor = DateTime(2000);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final day in kWeekdays)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 44,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      day,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      // Slots the editor does not offer (set by an admin) stay.
                      for (final slot
                          in {
                            ...kSlotChoices,
                            ...?value[day],
                          }.where(isValidSlot).toList()..sort(
                            (a, b) => slotTime(
                              anchor,
                              a,
                            ).compareTo(slotTime(anchor, b)),
                          ))
                        FilterChip(
                          key: Key('slot_${day}_$slot'),
                          label: Text(slot),
                          selected: value[day]?.contains(slot) ?? false,
                          onSelected: (_) => _toggle(day, slot),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
