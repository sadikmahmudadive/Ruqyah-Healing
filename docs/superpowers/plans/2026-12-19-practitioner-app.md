# Practitioner App Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Practitioner accounts (raki, therapist, doctor, hakim, physiotherapist, psychiatrist) get their own four-tab app, self-serve listings that patients can book once an admin approves them, and bookings that reach them.

**Architecture:** A listing is `therapists/{practitioner uid}`, so the existing appointment rules already route a booking to the practitioner (`therapist_id == uid`). `MainNavigationShell` picks `PractitionerShell` by role. All Firestore access sits behind small repository seams that tests fake. Patient app code changes only where real listings plug into the marketplace and booking.

**Tech Stack:** Flutter (Material 3), cloud_firestore, existing `context.tr` localisation (en, bn, ar, ur, id), `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-12-19-practitioner-app-design.md`

## Global Constraints

- Do not commit. The user commits; leave all changes in the working tree.
- Do not deploy Firestore rules until the user says so (Task 3 only dry-runs).
- Repo files are CRLF. Edit with the Edit tool, or `python -I` scripts that keep `\r\n`. Long inline shell commands are refused on Windows; put scripts in the scratchpad and run them.
- Baseline: `flutter analyze lib test` reports 20 info issues and nothing else; keep it at 20, no errors or warnings.
- No Firebase in tests: repositories are injected and faked (pattern: `FakeBookings` in `test/booking_test.dart`).
- Strings go through `context.tr('key')` and must exist in all five maps in `lib/localization/app_localizations.dart` (insert with a script after an existing key, as done for `logout_confirm_title`).
- Theme: `context.pageBg/cardBg/textPrimary/textSecondary`, `AppColors`, `ModernCard`, `PressScale`, `AppToast.show`. Light and dark must both work.
- Status strings in `appointments.status`: patient creates `pending`; practitioner accepts to `confirmed`, declines to `cancelled`, finishes to `completed`. Never write `scheduled` or `canceled`.
- `verified_status` values: `pending`, `verified_basic`, `verified_gold`. A new listing is `pending`, `rating` 0, `total_reviews` 0.
- Weekly hours keys are `Mon Tue Wed Thu Fri Sat Sun`; slots look like `10:30 AM` (parsed by `slotTime` in `booking_service.dart`).
- Specialty vocabulary is the marketplace's: `Ruqyah, Hijama, Acupuncture, Acupressure, Ayurvedic, Unani, Medicine, Pathology, Counseling`.
- Fees are BDT integers. No photo upload: image is an optional URL, otherwise initials.

## Review Focus

- A practitioner with no listing opens Today, Patients and Schedule: setup card or empty states, never a crash (Tasks 6, 7, 9, 10).
- A request the patient already cancelled must not be accepted or declined back to life (Task 7).
- A listing with empty weekly hours must show "no times available", not every default slot (Task 4).
- Fee 0, negative, non-numeric, or a name of only spaces must be refused by the setup form (Task 2).
- A practitioner must not be able to self-approve or set a rating, on create or update (Task 3).
- Appointments saved before this change have no patient name: show "Patient" (Task 1).

---

### Task 1: Appointment patient name and status helpers

**Files:**
- Modify: `lib/models/appointment_model.dart`, `lib/services/booking_service.dart`, `lib/screens/booking_confirmation_screen.dart`
- Test: `test/booking_test.dart`

**Interfaces:**
- Produces: `AppointmentModel.patientName` (`String`, default `''`, stored as `patient_name`); in `booking_service.dart`: `const kStatusPending = 'pending'`, `kStatusConfirmed = 'confirmed'`, `kStatusCancelled = 'cancelled'`, `kStatusCompleted = 'completed'`; `bool isRequest(AppointmentModel a)` (true only for `pending` and `pending_payment`); `String patientLabel(AppointmentModel a)` (name, or `'Patient'` when empty).

- [ ] **Step 1: Write failing tests** in `test/booking_test.dart`: confirming a booking stores `patientName == 'Amina'` (the fake user's name) and survives `toFirestore`/`fromMap`; `AppointmentModel.fromMap` of a map without `patient_name` gives `''` and `patientLabel` returns `'Patient'`; `isRequest` is true for `pending`, `pending_payment`, false for `confirmed`, `completed`, `cancelled`, `canceled`.
- [ ] **Step 2: Run** `flutter test test/booking_test.dart` and see the new tests fail.
- [ ] **Step 3: Implement** the field in `AppointmentModel` (constructor, `toFirestore`, `fromMap`), the constants and two functions in `booking_service.dart`, and pass `patientName: user.name` where `BookingConfirmationScreen` builds the appointment; use the constants for the `'pending'` and `'cancelled'` literals in those two files.
- [ ] **Step 4: Run** `flutter test test/booking_test.dart`; all pass.

### Task 2: Listing domain and repository

**Files:**
- Create: `lib/services/practitioner_listing.dart`
- Test: `test/practitioner_listing_test.dart`, `test/support/fake_practitioner.dart` (starts here, grows in later tasks)

**Interfaces:**
- Produces:
  - `const kWeekdays = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun']`, `const kSpecialties` (the vocabulary above).
  - `List<String> defaultSpecialtiesFor(String role)`: raki `[Ruqyah]`; therapist `[Ruqyah, Hijama, Acupuncture]`; doctor `[Medicine]`; hakim `[Unani]`; physiotherapist `[Acupressure]`; psychiatrist `[Counseling]`; anything else `[]`.
  - `class ListingDraft { String name; List<String> specialties; int experienceYears; int fee; String city; String address; String imageUrl; Map<String,List<String>> weeklyHours; }`
  - `Map<String,String> validateListing(ListingDraft d)` returns field-key to message (`name`, `specialties`, `fee`, `experience`, `city`, `hours`); empty map means valid. Rules: trimmed name 2 to 80 chars; at least one specialty, all from `kSpecialties`; `fee` 1 to 1000000; `experienceYears` 0 to 70; non-blank city; at least one slot in `weeklyHours`; every slot matches `^\d{1,2}:\d{2} (AM|PM)$`; every key in `kWeekdays`.
  - `abstract class ListingRepository { Stream<TherapistModel?> watch(String uid); Future<void> create(String uid, ListingDraft d); Future<void> update(String uid, ListingDraft d); Future<void> saveHours(String uid, Map<String,List<String>> hours); Stream<List<TherapistModel>> approved(); }`
  - `FirestoreListingRepository` (collection `therapists`, doc id = uid). `create` writes `TherapistModel.toFirestore()` with `therapistId = uid`, `verifiedStatus 'pending'`, `rating 0`, `totalReviews 0`, `createdAt now`; `update` and `saveHours` write only changed keys (`update()` on the doc, never touching `verified_status`, `rating`, `total_reviews`, `created_at`); `approved()` streams all listings and keeps `verifiedStatus != 'pending'`.
  - `Therapist toMarketplace(TherapistModel m)` (class `Therapist` in `bookings_tab.dart`): `id` = therapistId, `title` = specialties joined by `, `, `category` = first specialty (or `''`), `experience` = `'${years}+ yrs exp'`, `distance` = `'-'`, `nextSlot` = `''`, `price` = fee, `isVerified` = status != `pending`, `languages` = `[]`, avatar = image URL or `''`, lat/long from location. Add `final Map<String,List<String>>? weeklyHours` (default null) to `Therapist`; `toMarketplace` sets it.
- Consumes: `TherapistModel` (`lib/models/therapist_model.dart`).

- [ ] **Step 1: Write failing tests**: `defaultSpecialtiesFor` for each role; `validateListing` accepts a good draft and flags each bad case in Review Focus (fee `0`, `-5`, name `'   '`, no specialties, an unknown specialty, empty hours, slot `'25pm'`, day `'Monday'`); `toMarketplace` of a model with empty specialties gives `category ''` and does not throw; `toMarketplace(...).weeklyHours` equals the model's hours.
- [ ] **Step 2: Run** `flutter test test/practitioner_listing_test.dart`; fails (file missing).
- [ ] **Step 3: Implement** the file. Add an in-memory `FakeListings implements ListingRepository` to `test/support/fake_practitioner.dart` (records calls; `watch` and `approved` are broadcast streams backed by a map).
- [ ] **Step 4: Run** the test again; all pass.

### Task 3: Security rules for listings

**Files:**
- Modify: `firestore.rules`

**Interfaces:**
- Consumes: existing helpers `signedIn()`, `isOwner(uid)`, `isAdmin()`, `roleOf(uid)`, `isPractitionerRole(role)`, `unchanged(keys)`.

- [ ] **Step 1: Replace the `therapists/{therapistId}` match** with: `allow read: if true;` `allow create: if isOwner(therapistId) && isPractitionerRole(roleOf(request.auth.uid)) && request.resource.data.verified_status == 'pending' && request.resource.data.rating == 0 && request.resource.data.total_reviews == 0 && request.resource.data.therapist_id == therapistId;` `allow update: if (isOwner(therapistId) && isPractitionerRole(roleOf(request.auth.uid)) && unchanged(['verified_status','rating','total_reviews','created_at','therapist_id'])) || isAdmin();` `allow delete: if isAdmin();`. Keep the explanatory comment style of the file.
- [ ] **Step 2: Compile-check without deploying**: `firebase deploy --only firestore:rules --project ruqyah-healing-f1b46 --dry-run`. Expected: "rules file firestore.rules compiled successfully".
- [ ] **Step 3: Read the diff by hand** against Review Focus: a create with `verified_status: 'verified_gold'` or `rating: 5` is refused; an update that changes either is refused; a different user's uid is refused; patients (`roleOf == 'patient'`) are refused. Report the diff to the user; do not deploy.

### Task 4: Marketplace shows real listings; booking uses listing hours

**Files:**
- Modify: `lib/screens/therapist_marketplace_screen.dart`, `lib/screens/therapist_profile_screen.dart`, `lib/screens/book_appointment_screen.dart`
- Test: `test/marketplace_listings_test.dart`

**Interfaces:**
- Consumes: `ListingRepository.approved()`, `toMarketplace` (Task 2), `Therapist.weeklyHours`.
- Produces: `TherapistMarketplaceScreen({..., ListingRepository? listings})` (default `FirestoreListingRepository`); `BookAppointmentScreen({..., Map<String,List<String>>? weeklyHours})` (null means the current fixed slots).

- [ ] **Step 1: Write failing tests** (with `FakeListings`): an approved listing with `category 'Ruqyah'` appears in the Ruqyah list next to the samples; a `pending` listing does not; the sample list still renders when the stream errors. For booking: with `weeklyHours: {'Mon': ['9:00 AM']}` on a Monday only `9:00 AM` is offered and on a Tuesday the screen shows the text `No times available this day`; with `weeklyHours: {}` every day shows that text; with `null` the fixed slots appear as today.
- [ ] **Step 2: Run** both test files; fail.
- [ ] **Step 3: Implement.** In the marketplace, listen to `listings.approved()` in `initState`, map with `toMarketplace`, and build the filtered list from samples plus real ones (real ones first). Pass `therapist.weeklyHours` from the profile screen into `BookAppointmentScreen`. In `BookAppointmentScreen`, derive the slot list for the selected day from `weeklyHours[kWeekdays[day.weekday - 1]]` when it is non-null; keep `_isFree` filtering of past slots; show the empty text through `phrase(...)`.
- [ ] **Step 4: Run** both test files plus `flutter test test/booking_test.dart`; all pass.

### Task 5: Role gate, practitioner shell and nav bar

**Files:**
- Create: `lib/screens/practitioner/practitioner_shell.dart`, `lib/widgets/practitioner_nav_bar.dart`, `lib/services/app_role.dart`
- Modify: `lib/screens/main_navigation_shell.dart`
- Test: `test/practitioner_shell_test.dart`

**Interfaces:**
- Produces:
  - `typedef RoleStream = Stream<String> Function();` and `RoleStream defaultRoleStream` (current user's profile `role`, `'patient'` when signed out or on error) in `app_role.dart`.
  - `final ValueNotifier<bool> viewAsPatient = ValueNotifier(false);` in `app_role.dart` (session only).
  - `enum PractitionerTab { today, patients, schedule, profile }`; `PractitionerNavBar({required PractitionerTab current, required ValueChanged<PractitionerTab> onSelected})` (same floating pill look as `GlobalBottomNavBar`, Material icons, labels via `context.tr('prac_today'|'prac_patients'|'prac_schedule'|'prac_profile')`).
  - `PractitionerShell({super.key, this.initialTab = PractitionerTab.today})` showing placeholder pages until Tasks 6 to 10 replace them (`SizedBox.shrink` is fine).
  - `MainNavigationShell({initialTab, RoleStream? roleStream})`: shows `PractitionerShell` when the role is in `kPractitionerRoles` and `viewAsPatient.value` is false; otherwise the existing patient shell, unchanged. While the role is loading, show the patient shell (no flash of a spinner). When a practitioner is in the patient view, a slim bar above the patient shell reads `prac_back_to_practitioner` ("Back to practitioner view") and sets `viewAsPatient.value = false`.
- Strings: `prac_today, prac_patients, prac_schedule, prac_profile, prac_back_to_practitioner`.

- [ ] **Step 1: Write failing tests**: with a fake role stream emitting `'raki'`, `MainNavigationShell` shows the four practitioner labels and no `Services` label; emitting `'patient'` shows the existing five; emitting `'raki'` while `viewAsPatient.value == true` shows the patient shell with the back bar, and tapping the bar returns to the practitioner tabs; a role stream that errors shows the patient shell. Reset `viewAsPatient` in `tearDown`.
- [ ] **Step 2: Run** `flutter test test/practitioner_shell_test.dart`; fails.
- [ ] **Step 3: Implement** the files above and the strings in all five languages.
- [ ] **Step 4: Run** the new test and `flutter test test/widget_test.dart test/home_cards_test.dart test/services_tab_test.dart`; all pass.

### Task 6: Listing setup, status banner and practitioner Profile

**Files:**
- Create: `lib/screens/practitioner/listing_setup_screen.dart`, `lib/screens/practitioner/practitioner_profile_tab.dart`, `lib/screens/practitioner/listing_status.dart`
- Modify: `lib/screens/practitioner/practitioner_shell.dart`
- Test: `test/practitioner_profile_test.dart`

**Interfaces:**
- Consumes: `ListingRepository`, `ListingDraft`, `validateListing`, `defaultSpecialtiesFor`, `viewAsPatient`.
- Produces: `ListingSetupScreen({required String uid, required String role, required String name, required ListingRepository repository, TherapistModel? existing})` (creates when `existing == null`, otherwise updates; pops with `true` on success); `ListingStatusCard({TherapistModel? listing, VoidCallback onSetUp})` showing one of: no listing (button `prac_setup_listing`), `pending` (`prac_waiting_approval`: "Waiting for approval. Patients cannot find you yet."), `verified_basic` (`prac_verified`), `verified_gold` (`prac_verified_gold`); `PractitionerProfileTab({required ListingRepository repository, required JournalRepository journal, ...})` with the status card, Edit listing, share code card (reuse the code logic of `PatientJournalsScreen`; extract nothing, call `journal.shareCode`), a "View as patient" tile that sets `viewAsPatient.value = true` and replaces the route with `MainNavigationShell`, and the existing logout with confirmation (move that confirm dialog into a shared function `confirmLogout(BuildContext)` in `lib/screens/tabs/profile_tab.dart` and reuse it).
- Strings: `prac_setup_listing, prac_waiting_approval, prac_verified, prac_verified_gold, prac_edit_listing, prac_view_as_patient, prac_fee, prac_experience, prac_city, prac_address, prac_image_url, prac_save` plus one error string `prac_fix_fields`.

- [ ] **Step 1: Write failing tests** with `FakeListings` and `FakeJournal`: the status card shows each of its four states; submitting the setup form with an empty name shows the validation message under the name field and writes nothing; a valid form calls `create` once with `ListingDraft.fee` parsed from text and specialties prefilled from `defaultSpecialtiesFor('raki')`; a fee of `abc` and `0` are refused; with `existing` set it calls `update`, not `create`; tapping "View as patient" sets `viewAsPatient.value` true.
- [ ] **Step 2: Run** the test; fails.
- [ ] **Step 3: Implement** the screens; keep the form in one scrollable column using the app's `ModernCard`; weekly hours in the form are chosen with the editor built in Task 10 (`WeeklyHoursEditor`); until then use a minimal default of Mon to Fri `9:00 AM, 10:30 AM, 12:30 PM, 3:00 PM` and note that Task 10 replaces it. Wire the Profile tab into the shell.
- [ ] **Step 4: Run** the test; all pass.

### Task 7: Practitioner appointments, Today and accept/decline

**Files:**
- Create: `lib/services/practitioner_appointments.dart`, `lib/screens/practitioner/today_tab.dart`
- Modify: `lib/screens/practitioner/practitioner_shell.dart`, `test/support/fake_practitioner.dart`
- Test: `test/practitioner_today_test.dart`

**Interfaces:**
- Produces:
  - `abstract class PractitionerAppointments { Stream<List<AppointmentModel>> forPractitioner(String uid); Future<bool> respond(String id, {required bool accept}); Future<void> complete(String id, SessionLog log); }`. `respond` returns `false` and writes nothing when the stored status is no longer `pending`/`pending_payment` (use a Firestore transaction); otherwise writes `confirmed` or `cancelled` and returns `true`. `complete` writes `session_log` and `completed` and only when the status is `confirmed`.
  - `FirestoreAppointments` (query `appointments where therapist_id == uid`, no ordering in Firestore).
  - `class TodayView { List<AppointmentModel> requests; AppointmentModel? next; List<AppointmentModel> laterToday; List<AppointmentModel> recent; int today; int thisWeek; int completed; }` and `TodayView buildTodayView(List<AppointmentModel> all, DateTime now)`: `requests` are `isRequest` and not in the past, oldest first; `next` is the earliest `confirmed` one not yet started; `laterToday` are `confirmed` ones today after `next`; `recent` are `completed` ones, newest first, max 5; `today` counts non-cancelled appointments scheduled today; `thisWeek` Monday to Sunday of `now`; `completed` counts `completed`.
  - `TodayTab({required ListingRepository listings, required PractitionerAppointments appointments, required String uid, ...})`: with no listing it shows `ListingStatusCard` and no sessions; otherwise the counts, Requests with Accept/Decline buttons, Next session card (patient label, therapy type, time, online or chamber), Later today, Recent. After `respond` returns `false` it shows a toast `prac_request_changed` ("This request has changed") and the stream refreshes.
- Strings: `prac_requests, prac_next_session, prac_later_today, prac_recent, prac_accept, prac_decline, prac_request_changed, prac_no_sessions, prac_stat_today, prac_stat_week, prac_stat_done`.

- [ ] **Step 1: Write failing tests**: `buildTodayView` over a fixed list covers each bucket, the week boundary (Sunday night versus Monday morning), cancelled never counted, and an empty list; widget tests: no listing shows the setup card and no counts; a pending request shows the patient label (`Patient` when the name is empty) and Accept calls `respond(id, accept: true)`; when the fake `respond` returns `false` the toast text appears; Decline calls `respond(id, accept: false)`.
- [ ] **Step 2: Run** the test; fails.
- [ ] **Step 3: Implement** both files, the fake (`FakeAppointments` with `respond` honouring the same guard as the real one, so the guard is tested at the fake's level and read by hand in the Firestore version), and the strings.
- [ ] **Step 4: Run** the test; all pass.

### Task 8: Session notes and patient-side recommendations

**Files:**
- Create: `lib/screens/practitioner/session_notes_screen.dart`
- Modify: `lib/screens/practitioner/today_tab.dart`, `lib/screens/tabs/bookings_tab.dart`
- Test: `test/session_notes_test.dart`

**Interfaces:**
- Consumes: `PractitionerAppointments.complete`, `SessionLog` (`lib/models/appointment_model.dart`).
- Produces: `SessionNotesScreen({required AppointmentModel appointment, required PractitionerAppointments repository})`: a free-text "What happened" field (stored in `patientReaction`) and a "Recommendations" field (`practitionerRecommendations`), both up to 1000 characters; for `Hijama_*` and `Acupuncture_*` therapy types also a "Points treated" field (comma separated into `pointsTreated`). Save calls `complete` once and pops `true`; a double tap saves once. `AppointmentSession` gains `final String recommendations` (default `''`); a completed card on the patient's Bookings tab shows it under the time when non-empty.
- Today's Next session card gets a Complete button that opens the screen.
- Strings: `prac_complete, prac_what_happened, prac_recommendations, prac_points_treated, prac_save_notes, prac_notes_too_long`.

- [ ] **Step 1: Write failing tests**: Hijama type shows the points field and Ruqyah type does not; 1001 characters blocks saving; a valid save calls `complete` once with `pointsTreated == ['A', 'B']` from `'A, B'` and trimmed texts; two quick taps on Save make one call; when `complete` throws the screen stays open and shows a toast; the patient card shows recommendations when present and nothing extra when empty.
- [ ] **Step 2: Run**; fails.
- [ ] **Step 3: Implement** and add strings.
- [ ] **Step 4: Run** the new test and `flutter test test/booking_test.dart`; pass.

### Task 9: Patients tab

**Files:**
- Create: `lib/screens/practitioner/patients_tab.dart`
- Modify: `lib/screens/practitioner/practitioner_shell.dart`
- Test: `test/practitioner_patients_test.dart`

**Interfaces:**
- Consumes: `JournalRepository.grantedTo`, `JournalRepository.shareCode`, `PractitionerAppointments.forPractitioner`, `SymptomJournalScreen` (existing; see how `PatientJournalsScreen` opens it).
- Produces: `class PatientRow { String patientUid; String name; bool hasJournal; int sessions; DateTime? lastSession; }` and `List<PatientRow> mergePatients(List<JournalGrant> grants, List<AppointmentModel> appointments)`: one row per patient uid, name from the grant else the most recent appointment's `patientName` else `'Patient'`, `sessions` counts non-cancelled appointments, sorted by `lastSession` newest first then name; `PatientsTab({required JournalRepository journal, required PractitionerAppointments appointments, required String uid})`: a code card at the top (tap copies), a search field filtering by name, rows that open the journal when `hasJournal`, otherwise a sheet with that patient's appointment history.
- Strings: `prac_search_patients, prac_no_patients, prac_has_journal, prac_sessions_count`.

- [ ] **Step 1: Write failing tests**: `mergePatients` merges a grant and two appointments for the same uid into one row, leaves a booking-only patient with `hasJournal false`, ignores cancelled appointments in the count, and gives `'Patient'` for an unnamed booking-only patient; widget test: search filters rows; a journal-less row does not open the journal screen; an empty list shows `prac_no_patients`.
- [ ] **Step 2: Run**; fails. **Step 3: Implement** and add strings. **Step 4: Run**; pass.

### Task 10: Schedule tab and weekly hours editor

**Files:**
- Create: `lib/screens/practitioner/schedule_tab.dart`, `lib/screens/practitioner/weekly_hours_editor.dart`
- Modify: `lib/screens/practitioner/listing_setup_screen.dart`, `lib/screens/practitioner/practitioner_shell.dart`
- Test: `test/practitioner_schedule_test.dart`

**Interfaces:**
- Consumes: `ListingRepository.saveHours`, `PractitionerAppointments.forPractitioner`, `kWeekdays`, `slotTime`.
- Produces: `WeeklyHoursEditor({required Map<String,List<String>> value, required ValueChanged<Map<String,List<String>>> onChanged})`: per weekday a row of the fixed choices `9:00 AM, 10:30 AM, 12:30 PM, 3:00 PM, 4:30 PM, 6:00 PM` as toggle chips (no free text, so slots are always valid); `ScheduleTab({required ListingRepository listings, required PractitionerAppointments appointments, required String uid})`: the editor with Save (calls `saveHours`, only enabled when changed) and, below it, upcoming `confirmed` appointments grouped by day. With no listing it shows `ListingStatusCard`. The setup form from Task 6 now uses `WeeklyHoursEditor` in place of its default hours.
- Strings: `prac_weekly_hours, prac_upcoming, prac_hours_saved`.

- [ ] **Step 1: Write failing tests**: toggling a chip changes the emitted map and removes the day key when its last slot is switched off; Save is disabled until a change; saving calls `saveHours` with the edited map; an empty selection saves `{}` and shows a hint that patients will see no times; upcoming appointments are grouped under their day in time order; no listing shows the setup card.
- [ ] **Step 2: Run**; fails. **Step 3: Implement** and add strings. **Step 4: Run** this test and `flutter test test/practitioner_profile_test.dart`; pass.

### Task 11: Admin dashboard check, full verification

**Files:**
- Modify: `admin/api/test/api.spec.ts` (only if the check below fails)

- [ ] **Step 1: Confirm approval works in the dashboard**: add an API test that creates a therapist with `verified_status: 'pending'`, filters `GET /api/therapists?verified_status=pending` (returns it), updates it to `verified_basic` and filters again (no longer returned). Run `cd admin/api && npx jest`; all pass. (The filter and field already exist in `definitions.ts`; this pins the behaviour the spec relies on.)
- [ ] **Step 2: Parity of strings**: run `flutter test test/indonesian_language_test.dart` and any existing localisation test; all pass. Spot check that every `prac_*` key exists in all five maps with a script that counts occurrences (expected 5 each).
- [ ] **Step 3: Full run**: `flutter analyze lib test` (expected: 20 info issues, nothing else) then `flutter test` (expected: All tests passed).
- [ ] **Step 4: Report to the user**: what was built, the Task 3 rules diff awaiting a deploy decision, the manual checks that were not possible here (sign in as a raki on a phone, create a listing, approve it in the dashboard, book it from a patient account, accept it), and the known limits from the spec (no push alert for a new booking, no double-booking check, no photo upload).
