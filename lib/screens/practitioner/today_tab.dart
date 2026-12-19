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
import 'session_notes_screen.dart';
import 'practitioner_buttons.dart';

/// A practitioner's day: requests to answer, the next session and what is
/// coming later today.
class TodayTab extends StatefulWidget {
  final JournalUser me;
  final ListingRepository listings;
  final PractitionerAppointments appointments;

  /// "Now"; tests fix it.
  final DateTime Function()? clock;

  const TodayTab({
    super.key,
    required this.me,
    required this.listings,
    required this.appointments,
    this.clock,
  });

  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<TodayTab> {
  late final Stream<TherapistModel?> _listing = widget.listings.watch(
    widget.me.uid,
  );
  late final Stream<List<AppointmentModel>> _appointments = widget.appointments
      .forPractitioner(widget.me.uid);
  final _busy = <String>{};

  DateTime get _now => (widget.clock ?? DateTime.now)();

  void _say(String key) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.tr(key))));

  Future<void> _answer(AppointmentModel a, bool accept) async {
    if (!_busy.add(a.appointmentId)) return;
    setState(() {});
    try {
      final done = await widget.appointments.respond(
        a.appointmentId,
        accept: accept,
      );
      if (!done && mounted) _say('prac_request_changed');
    } catch (_) {
      if (mounted) _say('prac_save_failed');
    } finally {
      _busy.remove(a.appointmentId);
      if (mounted) setState(() {});
    }
  }

  String _when(AppointmentModel a) {
    final f = MaterialLocalizations.of(context);
    final t = a.scheduledTime;
    return '${f.formatMediumDate(t)} · '
        '${f.formatTimeOfDay(TimeOfDay.fromDateTime(t))}';
  }

  String _kind(AppointmentModel a) =>
      '${a.therapyType.split('_').first} · ${context.tr(a.therapyType.contains('Online') ? 'prac_online' : 'prac_chamber')}';

  Widget _stat(String value, String label) => Expanded(
    child: ModernCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: context.textSecondary),
          ),
        ],
      ),
    ),
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: context.textPrimary,
      ),
    ),
  );

  Widget _session(AppointmentModel a, {Widget? action}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: ModernCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  patientLabel(a),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_kind(a)}\n${_when(a)}',
                  style: TextStyle(color: context.textSecondary, height: 1.4),
                ),
              ],
            ),
          ),
          ?action,
        ],
      ),
    ),
  );

  Widget _completeButton(AppointmentModel a) => FilledButton(
    onPressed: () => Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            SessionNotesScreen(appointment: a, repository: widget.appointments),
      ),
    ),
    style: practitionerFilledStyle(context),
    child: Text(context.tr('prac_complete')),
  );

  Widget _request(AppointmentModel a) {
    final busy = _busy.contains(a.appointmentId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ModernCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              patientLabel(a),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${_kind(a)}\n${_when(a)}',
              style: TextStyle(color: context.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: practitionerOutlinedStyle(context),
                    onPressed: busy ? null : () => _answer(a, false),
                    child: Text(context.tr('prac_decline')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: busy ? null : () => _answer(a, true),
                    style: practitionerFilledStyle(context),
                    child: Text(context.tr('prac_accept')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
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
          context.tr('prac_today'),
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
        builder: (context, listingSnap) {
          final listing = listingSnap.data;
          final header = [
            if (listing == null || listing.verifiedStatus == 'pending')
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: ListingStatusCard(
                  listing: listing,
                  onSetUp: () => openListingSetup(
                    context,
                    widget.me,
                    widget.listings,
                    null,
                  ),
                ),
              ),
          ];
          // Without a listing nobody can book, so there is nothing to show.
          if (listing == null) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
              children: header,
            );
          }
          return StreamBuilder<List<AppointmentModel>>(
            stream: _appointments,
            builder: (context, snap) {
              final view = buildTodayView(snap.data ?? const [], _now);
              final empty =
                  view.requests.isEmpty &&
                  view.toClose.isEmpty &&
                  view.next == null &&
                  view.recent.isEmpty;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                children: [
                  ...header,
                  Row(
                    children: [
                      _stat('${view.today}', context.tr('prac_stat_today')),
                      const SizedBox(width: 10),
                      _stat('${view.thisWeek}', context.tr('prac_stat_week')),
                      const SizedBox(width: 10),
                      _stat('${view.completed}', context.tr('prac_stat_done')),
                    ],
                  ),
                  if (view.requests.isNotEmpty) ...[
                    _heading(context.tr('prac_requests')),
                    for (final a in view.requests) _request(a),
                  ],
                  if (view.toClose.isNotEmpty) ...[
                    _heading(context.tr('prac_to_close')),
                    for (final a in view.toClose)
                      _session(a, action: _completeButton(a)),
                  ],
                  if (view.next != null) ...[
                    _heading(context.tr('prac_next_session')),
                    _session(view.next!, action: _completeButton(view.next!)),
                  ],
                  if (view.laterToday.isNotEmpty) ...[
                    _heading(context.tr('prac_later_today')),
                    for (final a in view.laterToday) _session(a),
                  ],
                  if (view.recent.isNotEmpty) ...[
                    _heading(context.tr('prac_recent')),
                    for (final a in view.recent) _session(a),
                  ],
                  if (empty)
                    Padding(
                      padding: const EdgeInsets.only(top: 28),
                      child: Text(
                        context.tr('prac_no_sessions'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.textSecondary),
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
