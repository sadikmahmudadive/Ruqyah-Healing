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
3. **Make yourself super admin** (once):
   ```
   cd admin/api
   npm install
   npm run set-admin -- you@example.com --super
   ```
   Without `--super` the account becomes an ordinary admin. `--revoke` removes all admin access. The person must sign in again (or reload the dashboard) before it shows.

## Admins and super admins

- An **admin** can use everything in the dashboard and the in-app admin screens, except managing who is an admin.
- A **super admin** is also an admin, and can add and remove admins from the dashboard (**People → Admins**, or **Make admin** on a user's page). Adding an email that has no account yet creates the account (with a password you set) and its profile.
- Super admins cannot be changed, blocked or deleted from the dashboard, and nobody can remove their own admin access there. Make or remove a super admin only with the `set-admin` script, so a mistake in the browser can never lock everyone out.

## Run

```
# terminal 1
cd admin/api && npm run build && npm start        # http://localhost:4000/api

# terminal 2
cd admin/web && npm install && npm run dev        # http://localhost:3100
```

`admin/web/.env.local` already holds the app's public Firebase web config. Sign in at `/login` with the admin account.

## Hosting on Vercel

Two Vercel projects, both deployed from this repo's folders:

| Project | Folder | Address |
|---|---|---|
| `ruqyah-admin` (dashboard) | `admin/web` | https://ruqyah-admin.vercel.app |
| `ruqyah-admin-api` (API) | `admin/api` | https://ruqyah-admin-api.vercel.app/api |

Settings live in each project's Vercel environment variables:

- **API:** `FIREBASE_SERVICE_ACCOUNT` (the service account key as JSON or base64, stored as sensitive) and `WEB_ORIGIN` (the dashboard's address; several can be comma separated).
- **Dashboard:** `NEXT_PUBLIC_API_URL` (the API address ending in `/api`) and the four `NEXT_PUBLIC_FIREBASE_*` values from `admin/web/.env.example`.

Redeploy after a change: `cd admin/api` (or `admin/web`) and run `vercel deploy --prod`. Add `https://ruqyah-admin.vercel.app` under Firebase console > Authentication > Settings > Authorised domains, or Google sign-in is refused. If you move the dashboard to another address, update `WEB_ORIGIN` on the API, or the browser blocks every call.

## What each part can do

| Section | Web | In-app |
|---|---|---|
| Dashboard (counts, statuses, course sales, latest activity) | yes | counts |
| Users: edit name, phone, role; block; delete account | yes | edit name, phone, role |
| Admins: add (new or existing account), remove (super admin only) | yes | no |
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
