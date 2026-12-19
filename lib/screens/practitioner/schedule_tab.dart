import 'dart:async';

import 'package:flutter/material.dart';

import '../../localization/app_localizations.dart';
import '../../models/appointment_model.dart';
import '../../models/therapist_model.dart';
import '../../services/booking_service.dart';
import '../../services/practitioner_appointments.dart';
import '../../services/practitioner_listing.dart';
import '../../services/symptom_journal.dart';
import '../../theme/app_theme.dart';
import '../../widgets/modern_card.dart';
import 'listing_setup_screen.dart';
import 'listing_status.dart';
import 'weekly_hours_editor.dart';
import 'practitioner_buttons.dart';

/// When a practitioner takes bookings, and what is already booked.
class ScheduleTab extends StatefulWidget {
  final JournalUser me;
  final ListingRepository listings;
  final PractitionerAppointments appointments;

  const ScheduleTab({
    super.key,
    required this.me,
    required this.listings,
    required this.appointments,
  });

  @override
  State<ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends State<ScheduleTab> {
  late final Stream<TherapistModel?> _listing = widget.listings.watch(
    widget.me.uid,
  );
  List<AppointmentModel> _booked = const [];
  StreamSubscription<List<AppointmentModel>>? _sub;
  Map<String, List<String>>? _edited;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _sub = widget.appointments.forPractitioner(widget.me.uid).listen((a) {
      if (mounted) setState(() => _booked = a);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  bool _same(Map<String, List<String>> a, Map<String, List<String>> b) =>
      a.length == b.length &&
      a.entries.every(
        (e) =>
            b[e.key] != null &&
            b[e.key]!.length == e.value.length &&
            b[e.key]!.toSet().containsAll(e.value),
      );

  Future<void> _save(Map<String, List<String>> hours) async {
    if (_saving) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final saved = context.tr('prac_hours_saved');
    final failed = context.tr('prac_save_failed');
    try {
      await widget.listings.saveHours(widget.me.uid, hours);
      if (mounted) setState(() => _edited = null);
      messenger.showSnackBar(SnackBar(content: Text(saved)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _upcoming(List<AppointmentModel> all) {
    final now = DateTime.now();
    final items =
        all
            .where(
              (a) =>
                  a.status == kStatusConfirmed &&
                  !a.scheduledTime.isBefore(now),
            )
            .toList()
          ..sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
    if (items.isEmpty) return const SizedBox.shrink();
    final f = MaterialLocalizations.of(context);
    String? lastDay;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 10),
          child: Text(
            context.tr('prac_upcoming'),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
            ),
          ),
        ),
        for (final a in items) ...[
          if (f.formatMediumDate(a.scheduledTime) != lastDay)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 6),
              child: Text(
                lastDay = f.formatMediumDate(a.scheduledTime),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: context.textSecondary,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ModernCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      patientLabel(a),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    f.formatTimeOfDay(TimeOfDay.fromDateTime(a.scheduledTime)),
                    style: TextStyle(color: context.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(
        backgroundColor: context.pageBg,
        automaticallyImplyLeading: false,
        title: Text(
          context.tr('prac_schedule'),
          style: TextStyle(
            fontFamily: 'Cinzel',
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
      ),
      body: StreamBuilder<TherapistModel?>(
        stream: _listing,
        builder: (context, snap) {
          final listing = snap.data;
          if (listing == null) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
              children: [
                ListingStatusCard(
                  listing: null,
                  onSetUp: () => openListingSetup(
                    context,
                    widget.me,
                    widget.listings,
                    null,
                  ),
                ),
              ],
            );
          }
          final stored = listing.scheduling.weeklyHours;
          final hours = _edited ?? stored;
          final changed = !_same(hours, stored);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
            children: [
              Text(
                context.tr('prac_weekly_hours'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              WeeklyHoursEditor(
                value: hours,
                onChanged: (v) => setState(() => _edited = v),
              ),
              if (hours.isEmpty)
                Padding(
                  key: const Key('no_hours_hint'),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    context.tr('prac_no_hours_hint'),
                    style: const TextStyle(color: Color(0xFF9A6A07)),
                  ),
                ),
              FilledButton(
                key: const Key('save_hours'),
                onPressed: changed && !_saving ? () => _save(hours) : null,
                style: practitionerFilledStyle(
                  context,
                  minimumSize: const Size.fromHeight(50),
                ),
                child: Text(context.tr('prac_save_hours')),
              ),
              _upcoming(_booked),
            ],
          );
        },
      ),
    );
  }
}
