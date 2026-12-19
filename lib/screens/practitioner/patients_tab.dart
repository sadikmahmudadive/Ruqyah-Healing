import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_localizations.dart';
import '../../models/appointment_model.dart';
import '../../services/booking_service.dart';
import '../../services/practitioner_appointments.dart';
import '../../services/symptom_journal.dart';
import '../../theme/app_theme.dart';
import '../../widgets/animations/page_transitions.dart';
import '../../widgets/animations/shimmer.dart';
import '../../widgets/modern_card.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/illustrations/ruqyah_illustrations.dart';
import '../symptom_journal_screen.dart';
import 'practitioner_ui.dart';

/// One patient the practitioner knows, from a shared journal, a booking or both.
class PatientRow {
  final String patientUid;
  final String name;
  final bool hasJournal;
  final int sessions;
  final DateTime? lastSession;

  const PatientRow({
    required this.patientUid,
    required this.name,
    required this.hasJournal,
    required this.sessions,
    required this.lastSession,
  });
}

List<PatientRow> mergePatients(
  List<JournalGrant> grants,
  List<AppointmentModel> appointments,
) {
  final uids = {
    for (final g in grants) g.patientUid,
    for (final a in appointments) a.patientId,
  };
  final rows = <PatientRow>[
    for (final uid in uids)
      () {
        final granted = grants.where((g) => g.patientUid == uid).firstOrNull;
        final mine = appointments.where((a) => a.patientId == uid).toList()
          ..sort((a, b) => b.scheduledTime.compareTo(a.scheduledTime));
        final live = mine.where((a) => !a.status.startsWith('cancel'));
        final named = mine.where((a) => a.patientName.isNotEmpty).firstOrNull;
        return PatientRow(
          patientUid: uid,
          name: granted != null && granted.patientName.isNotEmpty
              ? granted.patientName
              : named != null
              ? patientLabel(named)
              : 'Patient',
          hasJournal: granted != null,
          sessions: live.length,
          lastSession: mine.firstOrNull?.scheduledTime,
        );
      }(),
  ];
  rows.sort((a, b) {
    final la = a.lastSession, lb = b.lastSession;
    if (la != null && lb != null) {
      final c = lb.compareTo(la);
      if (c != 0) return c;
    } else if (la != null) {
      return -1;
    } else if (lb != null) {
      return 1;
    }
    return a.name.compareTo(b.name);
  });
  return rows;
}

/// The people a practitioner treats, with the code patients use to share a
/// journal.
class PatientsTab extends StatefulWidget {
  final JournalUser me;
  final JournalRepository journal;
  final PractitionerAppointments appointments;

  const PatientsTab({
    super.key,
    required this.me,
    required this.journal,
    required this.appointments,
  });

  @override
  State<PatientsTab> createState() => _PatientsTabState();
}

class _PatientsTabState extends State<PatientsTab> {
  late final Stream<List<JournalGrant>> _grants = widget.journal.grantedTo(
    widget.me.uid,
  );
  late final Stream<List<AppointmentModel>> _appointments = widget.appointments
      .forPractitioner(widget.me.uid);
  // Null until each stream has answered (or failed).
  List<JournalGrant>? _grantList;
  List<AppointmentModel>? _appointmentList;
  String _query = '';
  final _subs = <StreamSubscription<Object?>>[];
  late final Future<String> _code = widget.journal.shareCode(widget.me);

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _subs.add(
      _grants.listen(
        (g) {
          if (mounted) setState(() => _grantList = g);
        },
        onError: (_) {
          if (mounted) setState(() => _grantList = const []);
        },
      ),
    );
    _subs.add(
      _appointments.listen(
        (a) {
          if (mounted) setState(() => _appointmentList = a);
        },
        onError: (_) {
          if (mounted) setState(() => _appointmentList = const []);
        },
      ),
    );
  }

  void _open(PatientRow row) {
    if (row.hasJournal) {
      Navigator.of(context).push(
        AppPageRoute.sharedAxis(
          SymptomJournalScreen(
            patientUid: row.patientUid,
            patientName: row.name,
            repository: widget.journal,
          ),
        ),
      );
      return;
    }
    final f = MaterialLocalizations.of(context);
    final history =
        (_appointmentList ?? const <AppointmentModel>[])
            .where((a) => a.patientId == row.patientUid)
            .toList()
          ..sort((a, b) => b.scheduledTime.compareTo(a.scheduledTime));
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              row.name,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            for (final a in history)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(a.therapyType.split('_').first),
                subtitle: Text(
                  '${f.formatMediumDate(a.scheduledTime)} · ${a.status}',
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loading = _grantList == null || _appointmentList == null;
    final all = mergePatients(
      _grantList ?? const [],
      _appointmentList ?? const [],
    );
    final q = _query.trim().toLowerCase();
    final rows = q.isEmpty
        ? all
        : all.where((r) => r.name.toLowerCase().contains(q)).toList();
    return PractitionerPage(
      header: PractitionerHeader(
        eyebrow: widget.me.name,
        title: context.tr('prac_patients'),
        child: TextField(
          key: const Key('patient_search'),
          onChanged: (v) => setState(() => _query = v),
          style: const TextStyle(color: Colors.white),
          cursorColor: Colors.white,
          decoration: InputDecoration(
            hintText: context.tr('prac_search_patients'),
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
            prefixIcon: const Icon(Icons.search_rounded, color: Colors.white),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ),
      children: [
        FutureBuilder<String>(
          future: _code,
          builder: (context, snap) {
            final code = snap.data;
            if (code == null) {
              return const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: ShimmerBox(height: 62, radius: 20),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: ModernCard(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: code));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(context.tr('prac_code_copied'))),
                  );
                },
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('prac_my_code'),
                        style: TextStyle(color: context.textSecondary),
                      ),
                    ),
                    Text(
                      code,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2,
                        color: context.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        if (loading)
          const SkeletonList()
        else if (rows.isEmpty)
          EmptyState(
            kind: FlatIllustrationKind.community,
            title: context.tr('prac_no_patients'),
          ),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ModernCard(
              onTap: () => _open(r),
              child: Row(
                children: [
                  PersonAvatar(r.name),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (r.sessions > 0)
                              '${r.sessions} ${context.tr('prac_sessions_count')}',
                            if (r.hasJournal) context.tr('prac_has_journal'),
                          ].join(' · '),
                          style: TextStyle(color: context.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: context.textSecondary,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
