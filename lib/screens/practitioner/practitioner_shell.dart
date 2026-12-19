import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/practitioner_appointments.dart';
import '../../services/practitioner_listing.dart';
import '../../services/symptom_journal.dart';
import '../../theme/app_theme.dart';
import '../../widgets/animations/animations.dart';
import '../../widgets/practitioner_nav_bar.dart';
import '../../widgets/skeletons.dart';
import 'patients_tab.dart';
import 'practitioner_profile_tab.dart';
import 'schedule_tab.dart';
import 'today_tab.dart';
import '../../widgets/app_background.dart';

/// What a practitioner (raki, therapist, doctor and the other practitioner
/// roles) sees instead of the patient tabs.
class PractitionerShell extends StatefulWidget {
  final PractitionerTab initialTab;
  final ListingRepository? listings;
  final JournalRepository? journal;
  final PractitionerAppointments? appointments;

  const PractitionerShell({
    super.key,
    this.initialTab = PractitionerTab.today,
    this.listings,
    this.journal,
    this.appointments,
  });

  @override
  State<PractitionerShell> createState() => _PractitionerShellState();
}

class _PractitionerShellState extends State<PractitionerShell> {
  late PractitionerTab _tab = widget.initialTab;
  late final ListingRepository _listings =
      widget.listings ?? const FirestoreListingRepository();
  late final JournalRepository _journal =
      widget.journal ?? FirestoreJournalRepository();
  late final PractitionerAppointments _appointments =
      widget.appointments ?? const FirestoreAppointments();

  /// Who is signed in; null when that cannot be read.
  late final Future<JournalUser?> _me = _journal.me().then<JournalUser?>(
    (me) => me,
    onError: (_) => null,
  );

  Widget _page(PractitionerTab tab, JournalUser me) => switch (tab) {
    PractitionerTab.profile => PractitionerProfileTab(
      me: me,
      listings: _listings,
      journal: _journal,
    ),
    PractitionerTab.today => TodayTab(
      me: me,
      listings: _listings,
      appointments: _appointments,
    ),
    PractitionerTab.patients => PatientsTab(
      me: me,
      journal: _journal,
      appointments: _appointments,
    ),
    PractitionerTab.schedule => ScheduleTab(
      me: me,
      listings: _listings,
      appointments: _appointments,
    ),
  };

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: context.darkHeaderOverlayStyle,
      child: AppScaffold(
        extendBody: true,
        body: FutureBuilder<JournalUser?>(
          future: _me,
          builder: (context, snapshot) {
            final me = snapshot.data;
            if (me == null) {
              return Center(
                child: snapshot.connectionState == ConnectionState.done
                    ? const SizedBox.shrink()
                    : const SafeArea(child: SkeletonPage()),
              );
            }
            return AnimatedSwitcher(
              duration: AppMotion.base,
              switchInCurve: AppMotion.smooth,
              switchOutCurve: AppMotion.exit,
              child: KeyedSubtree(key: ValueKey(_tab), child: _page(_tab, me)),
            );
          },
        ),
        bottomNavigationBar: PractitionerNavBar(
          current: _tab,
          onSelected: (t) => setState(() => _tab = t),
        ),
      ),
    );
  }
}
