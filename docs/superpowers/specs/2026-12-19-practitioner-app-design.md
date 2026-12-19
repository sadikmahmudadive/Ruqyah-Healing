# Practitioner app: design

Status: awaiting approval. Date: 2026-12-19.

## Intent

Today every account gets the same five patient tabs. A raki, therapist,
doctor, hakim, physiotherapist or psychiatrist who signs up sees the patient
app, plus one extra Profile entry (Patient journals). Worse, patients cannot
book a real practitioner: the marketplace lists ten hard-coded sample
therapists, and the `therapists` collection in Firestore is only touched by the
admin dashboard.

Goal: a practitioner signs up, sets up a listing, gets approved, receives
bookings from patients and runs their work from the app: today's sessions,
requests to accept or decline, their patients' shared journals, their weekly
hours. Patients keep the current app, and can now book real practitioners.

## Goals

- Practitioner roles get their own navigation and screens (see below).
- A practitioner builds their own listing in the app (self-serve). It stays
  hidden until an admin approves it in the dashboard.
- Approved listings appear in the patient marketplace next to the samples and
  can be booked; the booking reaches the practitioner.
- A practitioner accepts or declines a request, completes a session and writes
  session notes.
- A practitioner reaches patients who shared a journal, and the journal screens
  already built.

## Non-goals

- Payments or earnings screens (payments are simulated in the app).
- Video calling beyond the existing consultation screen; chat; reviews and
  ratings (new listings start at 0 reviews).
- Photo upload (no Firebase Storage in the project): listings show initials, or
  a pasted image URL.
- Push notifications for a new booking (needs Cloud Functions). The Today
  screen is a live stream instead.
- Days off, double-booking prevention, recurring availability rules beyond a
  weekly pattern.
- Role-specific clinical tools beyond one shared session-notes form.

## Anti-goals

- A practitioner must never see health data a patient did not choose to share.
  They see only: the appointment (patient name, type, time), and journals
  shared through the existing grant code.
- A practitioner must never be able to approve themselves, set their own
  rating or review count, or edit anyone else's listing.
- Patients must not lose anything. The patient app is unchanged unless a
  practitioner switches to it.

## Constraints found in the code

- `firestore.rules` already lets the appointment's `therapist_id` user read and
  update that appointment (the parties can never be swapped). So **if a
  listing's id is the practitioner's uid, a booking made against it reaches
  that practitioner with no new appointment rules.**
- `therapists/{id}` is `write: isAdmin()` today. It needs an owner rule.
- The marketplace is hard-coded (`therapist_marketplace_screen.dart`, class
  `Therapist` in `bookings_tab.dart`). Firestore listings must be mapped into
  that class.
- Appointments do not store the patient's name, so a practitioner could not
  tell who booked.
- Roles are fixed at sign-up and cannot be changed from the app (rules). The
  role list lives in `kPractitionerRoles` (`services/symptom_journal.dart`).
- Repo conventions: Flutter Material 3, `context.tr` strings in 5 languages
  (en, bn, ar, ur, id), repository seams faked in tests, `flutter analyze`
  baseline of 20 infos, files are CRLF, no Firebase in tests.

## Approaches considered

1. **Self-serve listing, id = practitioner uid (chosen by the user).** The
   practitioner creates `therapists/{uid}`; admin approves by setting
   `verified_status`. Least new infrastructure; booking routing is free.
2. **Admin links accounts to listings.** Rejected by the user: manual work per
   practitioner.
3. **Separate `practitioners` collection plus a Cloud Function that publishes
   an approved copy.** Cleaner permissions, but needs Functions (not set up),
   and a second source of truth. Rejected.

## Design

### Navigation

`MainNavigationShell` chooses by role. Patients and admins: unchanged. A
practitioner role gets `PractitionerShell` with four tabs, using the same
bottom bar look:

```
[ Today ]  [ Patients ]  [ Schedule ]  [ Profile ]
```

Profile has "Switch to patient view" (my call: practitioners are also people
who may want to book or learn). The choice is kept for the session, and a
banner in the patient view says how to switch back.

### Listing (`therapists/{uid}`)

First time in, Today shows a setup card instead of sessions. Setup form fields:
display name (prefilled from the account), specialties (chosen from the
services the booking flow supports, defaults by role), years of experience,
fee per session in BDT, city and chamber address, optional image URL, weekly
hours. Saving writes the listing with `verified_status: 'pending'`, rating 0,
reviews 0.

Status chip everywhere the listing is mentioned: Pending approval, Verified,
Verified gold (the three existing `verified_status` values). While pending the
practitioner sees "Waiting for approval. Patients cannot find you yet."

Role to default specialties (editable): raki: Ruqyah; therapist: Ruqyah,
Hijama, Acupuncture; doctor: General medicine; hakim: Unani; physiotherapist:
Physiotherapy; psychiatrist: Psychiatry/Psychology.

### Marketplace and booking (patient side)

The marketplace shows the 10 samples plus every Firestore listing whose
`verified_status` is not `pending`, mapped into `Therapist` (id = document id).
Booking proceeds as today with `therapist_id` = listing id. New: the appointment
also stores `patient_name`.

### Today

Streams `appointments where therapist_id == uid`. Sections: Requests (status
awaiting the practitioner), Next session (time, patient name, type, online or
chamber), Later today, Recent. Actions: Accept (to the confirmed/scheduled
status the app already uses), Decline (to cancelled), Complete (opens session
notes). Counts: today, this week, completed.

### Session notes

On Complete: free-text notes and recommendations, plus (for Hijama and
Acupuncture types) the existing `SessionLog` fields (points treated, reaction).
Saved to `appointments/{id}.session_log` and status `completed`. The patient
sees the recommendations on their completed booking.

### Patients

Two sources merged by patient id: patients who shared a journal (existing
`journal_access` grants) and patients with an appointment. Each row opens the
existing journal screen where a grant exists; otherwise shows only the
appointment history. The practitioner's share code card (existing) sits at the
top with copy.

### Schedule

Edit `scheduling.weekly_hours` (per weekday, list of slots like "10:30 AM",
the format `slotTime` already parses) and see upcoming sessions grouped by day.

### Profile

Listing summary and status, edit listing, share code, switch to patient view,
language, notification settings, logout (reuse existing screens and the
confirmed logout).

### Admin dashboard

Therapists list gets a "Pending approval" filter on `verified_status` and the
existing edit form is where an admin sets Verified or Verified gold. Listings
created by practitioners show who owns them (the id is the user's uid).

### Security rules

`therapists/{id}`: `read` stays public. `create` only when the signed-in user
is `id`, has a practitioner role, and sets `verified_status == 'pending'`,
`rating == 0`, `total_reviews == 0`. `update` only by the owner while keeping
`verified_status`, `rating`, `total_reviews`, `created_at` unchanged
(`unchanged([...])`), or by an admin. `delete` stays admin-only. No change to
appointment rules; appointment create stays patient-only.

## Decisions I made (not yours)

- Practitioners can switch to the patient view.
- Approval is the admin setting `verified_status` in the dashboard; no
  separate "approved" flag.
- Fee is in BDT, matching the rest of the app.
- Image is a pasted URL only (no upload).
- New listing slots come from `scheduling.weekly_hours`; `booked_slots` is not
  maintained (no double-booking check).
- Status vocabulary: reuse whatever the booking flow already writes; the plan
  must check the exact strings (the model comment and the dashboard disagree).

## Left to the builder

- Exact visual design, within the existing theme (`context.cardBg`, `AppType`,
  `ModernCard`, `PressScale`), light and dark.
- Mapping from `TherapistModel` to the marketplace `Therapist` class
  (distance, next slot).
- Strings in all five languages.
- Tests: repository fakes for listings and appointments; widget tests for
  setup, accept/decline/complete, and the marketplace merge; rules reviewed by
  hand and deployed only after approval.

## Order of work

1. Listing model, repository, rules, admin filter.
2. Practitioner shell, setup, Profile.
3. Marketplace merge and booking stores `patient_name`.
4. Today and session notes.
5. Patients and Schedule.
