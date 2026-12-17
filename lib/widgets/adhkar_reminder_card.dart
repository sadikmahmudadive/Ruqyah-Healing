import 'package:flutter/material.dart';

import '../services/adhkar_reminder_service.dart';
import '../services/notification_center.dart';
import '../services/notification_prefs.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import 'modern_card.dart';

/// Shows when the next evening adhkar reminder is due; tap to change it.
class AdhkarReminderCard extends StatefulWidget {
  const AdhkarReminderCard({super.key});

  @override
  State<AdhkarReminderCard> createState() => _AdhkarReminderCardState();
}

class _AdhkarReminderCardState extends State<AdhkarReminderCard>
    with WidgetsBindingObserver {
  final _prefs = NotificationPrefs.instance;
  bool _allowed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _prefs.load();
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from system settings, or a new day.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPermission();
  }

  Future<void> _checkPermission() async {
    final allowed = await NotificationService.areEnabled();
    if (mounted) setState(() => _allowed = allowed);
  }

  Future<void> _askPermission() async {
    if (await NotificationService.areEnabled()) return;
    await NotificationService.requestPermission();
    await _checkPermission();
    if (_allowed) await NotificationCenter.resync();
  }

  Future<void> _pickTime() async {
    final minute = _prefs.adhkarMinute;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (time == null) return;
    await _prefs.setAdhkarMinute(time.hour * 60 + time.minute);
  }

  Future<void> _edit() async {
    if (_prefs.adhkarEnabled) await _askPermission();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListenableBuilder(
          listenable: _prefs,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                title: const Text('Remind me every day'),
                value: _prefs.adhkarEnabled,
                onChanged: (on) async {
                  await _prefs.setAdhkarEnabled(on);
                  if (on) await _askPermission();
                },
              ),
              ListTile(
                title: const Text('Time'),
                trailing: Text(_time(context)),
                enabled: _prefs.adhkarEnabled,
                onTap: _pickTime,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  String _time(BuildContext context) {
    final minute = _prefs.adhkarMinute;
    return MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
  }

  String _status(BuildContext context) {
    if (!_prefs.adhkarEnabled) return 'Off';
    if (!_allowed) return 'Notifications are blocked';
    final now = DateTime.now();
    final next = AdhkarReminderService.nextAt(_prefs.adhkarMinute, now);
    final day = next.day == now.day ? 'Today' : 'Tomorrow';
    return '$day, ${_time(context)}';
  }

  @override
  Widget build(BuildContext context) {
    return ModernCard(
      onTap: _edit,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.tintSand,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Center(
              child: Text('⏰', style: TextStyle(fontSize: 22)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Evening adhkar reminder',
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                ListenableBuilder(
                  listenable: _prefs,
                  builder: (context, _) => Text(
                    _status(context),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      color: context.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.textSecondary),
        ],
      ),
    );
  }
}
