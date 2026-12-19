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
import '../../widgets/modern_card.dart';
import '../symptom_journal_screen.dart';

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
  List<JournalGrant> _grantList = const [];
  List<AppointmentModel> _appointmentList = const [];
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
      _grants.listen((g) {
        if (mounted) setState(() => _grantList = g);
      }, onError: (_) {}),
    );
    _subs.add(
      _appointments.listen((a) {
        if (mounted) setState(() => _appointmentList = a);
      }, onError: (_) {}),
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
        _appointmentList.where((a) => a.patientId == row.patientUid).toList()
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
    final all = mergePatients(_grantList, _appointmentList);
    final q = _query.trim().toLowerCase();
    final rows = q.isEmpty
        ? all
        : all.where((r) => r.name.toLowerCase().contains(q)).toList();
    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(
        backgroundColor: context.pageBg,
        automaticallyImplyLeading: false,
        title: Text(
          context.tr('prac_patients'),
          style: TextStyle(
            fontFamily: 'Cinzel',
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        children: [
          FutureBuilder<String>(
            future: _code,
            builder: (context, snap) {
              final code = snap.data;
              if (code == null) return const SizedBox.shrink();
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
          TextField(
            key: const Key('patient_search'),
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: context.tr('prac_search_patients'),
              prefixIcon: const Icon(Icons.search_rounded),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 28),
              child: Text(
                context.tr('prac_no_patients'),
                textAlign: TextAlign.center,
                style: TextStyle(color: context.textSecondary),
              ),
            ),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ModernCard(
                onTap: () => _open(r),
                child: Row(
                  children: [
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
      ),
    );
  }
}
