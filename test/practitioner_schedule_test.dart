import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/practitioner/schedule_tab.dart';
import 'package:ruqyahhealing/screens/practitioner/weekly_hours_editor.dart';

import 'package:ruqyahhealing/services/symptom_journal.dart';

import 'support/fake_practitioner.dart';

const me = JournalUser(uid: 'p1', name: 'Ustadh Karim', role: 'raki');

void main() {
  testWidgets('toggling a chip changes the map; last slot removes the day', (
    tester,
  ) async {
    Map<String, List<String>> value = {
      'Mon': ['9:00 AM'],
    };
    final seen = <Map<String, List<String>>>[];
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, set) => Scaffold(
            body: SingleChildScrollView(
              child: WeeklyHoursEditor(
                value: value,
                onChanged: (v) {
                  seen.add(v);
                  set(() => value = v);
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('slot_Mon_10:30 AM')));
    await tester.pump();
    expect(seen.last['Mon'], ['9:00 AM', '10:30 AM']);
    await tester.tap(find.byKey(const Key('slot_Mon_9:00 AM')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('slot_Mon_10:30 AM')));
    await tester.pump();
    expect(seen.last.containsKey('Mon'), false);
  });

  testWidgets('Save is disabled until a change, then saves the map', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final listings = FakeListings(mine: listingModel());
    await tester.pumpWidget(
      MaterialApp(
        home: ScheduleTab(
          listings: listings,
          appointments: FakeAppointments([]),
          me: me,
        ),
      ),
    );
    await tester.pumpAndSettle();
    FilledButton save() =>
        tester.widget<FilledButton>(find.byKey(const Key('save_hours')));
    expect(save().onPressed, isNull);
    await tester.tap(find.byKey(const Key('slot_Tue_9:00 AM')));
    await tester.pump();
    expect(save().onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('save_hours')));
    await tester.pumpAndSettle();
    expect(listings.savedHours.single, {
      'Mon': ['9:00 AM'],
      'Tue': ['9:00 AM'],
    });
  });

  testWidgets('an empty selection saves {} and warns', (tester) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final listings = FakeListings(mine: listingModel());
    await tester.pumpWidget(
      MaterialApp(
        home: ScheduleTab(
          listings: listings,
          appointments: FakeAppointments([]),
          me: me,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('slot_Mon_9:00 AM')));
    await tester.pump();
    expect(find.byKey(const Key('no_hours_hint')), findsOneWidget);
    await tester.tap(find.byKey(const Key('save_hours')));
    await tester.pumpAndSettle();
    expect(listings.savedHours.single, isEmpty);
  });

  testWidgets('upcoming confirmed sessions are listed in time order', (
    tester,
  ) async {
    final soon = DateTime.now().add(const Duration(days: 2));
    final listings = FakeListings(mine: listingModel());
    await tester.pumpWidget(
      MaterialApp(
        home: ScheduleTab(
          listings: listings,
          appointments: FakeAppointments([
            appt('b', DateTime(soon.year, soon.month, soon.day, 15),
                status: 'confirmed', patient: 'Later One'),
            appt('a', DateTime(soon.year, soon.month, soon.day, 9),
                status: 'confirmed', patient: 'Early One'),
            appt('c', DateTime(soon.year, soon.month, soon.day, 11),
                status: 'pending', patient: 'Only Asked'),
          ]),
          me: me,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Early One'), 300);
    final early = tester.getTopLeft(find.text('Early One')).dy;
    await tester.scrollUntilVisible(find.text('Later One'), 300);
    expect(find.text('Only Asked'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Later One')).dy,
      isNot(equals(early)),
    );
  });

  testWidgets('without a listing the setup card shows', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ScheduleTab(
          listings: FakeListings(),
          appointments: FakeAppointments([]),
          me: me,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('save_hours')), findsNothing);
    expect(find.text('Set up your listing'), findsOneWidget);
  });
}
