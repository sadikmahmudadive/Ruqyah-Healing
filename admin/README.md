# Ruqyah Healing admin

Two ways in, one set of rules:

| Part | What it is |
|---|---|
| `admin/api` | NestJS API. Uses the Firebase Admin SDK, so it can do what the rules forbid a phone (block or delete an account, grant admin, write the activity log). |
| `admin/web` | Next.js dashboard. Signs in with Firebase, calls the API. Tables and forms are drawn from the API's `GET /api/meta`, so a new field is added in one place. |
| `lib/screens/admin` | In-app admin screens (Profile → Admin panel). Talk to Firestore directly; the security rules decide. |

**Who is an admin:** an account with the Firebase custom claim `admin: true`. Nothing in the app can set it. The API checks it on every request, the Firestore rules check it on every write, and the app only uses it to decide whether to show the menu entry.

## One-time setup

1. **Service account key.** Firebase console → Project settings → Service accounts → *Generate new private key*. Save it as `admin/api/service-account.json` (git ignores it; never commit it).
2. **API settings.** In `admin/api` copy `.env.example` to `.env`.
3. **Make yourself admin** (once):
   ```
   cd admin/api
   npm install
   npm run set-admin -- you@example.com
   ```
   `--revoke` takes it away again. The person must sign in again (or reload the dashboard) before it shows.

## Run

```
# terminal 1
cd admin/api && npm run build && npm start        # http://localhost:4000/api

# terminal 2
cd admin/web && npm install && npm run dev        # http://localhost:3100
```

`admin/web/.env.local` already holds the app's public Firebase web config. Sign in at `/login` with the admin account.

## What each part can do

| Section | Web | In-app |
|---|---|---|
| Dashboard (counts, statuses, course sales, latest activity) | yes | counts |
| Users: edit name, phone, role; make admin; block; delete account | yes | edit name, phone, role |
| Courses: create, edit modules, lessons, quiz questions; enrolments | yes | edit basic fields, delete |
| Learn lessons | full | full |
| Therapists: create, edit location and weekly hours | yes | edit basic fields, delete |
| Appointments: change status, delete | yes | yes |
| Orders: change status | yes | yes |
| Wallpapers | full | full |
| Practitioner codes: revoke | yes | yes |
| Activity log (who changed what) | yes | not written |

Health profiles, billing data and device tokens are never sent to the dashboard.

## Firestore rules

`firestore.rules` already lets an admin write the content collections. One addition is needed for the in-app screens: admins may *list* `doctor_codes`. Deploy with `firebase deploy --only firestore:rules`. The `admin_audit` collection the API writes is closed to every client by the final catch-all rule.

## Limits worth knowing

- Lists read up to 500 documents and search them in memory (no Firestore indexes to maintain). Fine for this app's size; a very large collection needs real pagination and search.
- Image and video fields take URLs. There is no upload to Firebase Storage yet.
- Course payments in the app are simulated, so the dashboard's "sales" figure is paid enrolments times price, not money received.
- Admin changes made from the phone are not recorded in the activity log.

## Tests

```
cd admin/api && npm test
cd admin/web && npm test
flutter test test/admin_panel_test.dart
```
