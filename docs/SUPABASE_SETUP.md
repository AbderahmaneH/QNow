# QNow backend: what is live and how to set it up again

Everything below is **already set up** on the live project. This page records
what exists, how to check it, and how to rebuild it from scratch.

| Piece | Where |
| --- | --- |
| Supabase project | `QNow`, ref `drkjmzbsvfnmwbwrddmk`, Frankfurt, Free plan |
| Firebase project | `qnow-77ce4` (Android app `com.qnow.app`, Spark plan) |
| Website | <https://qnow-77ce4.web.app> (Firebase Hosting, files in `website/`) |
| APK downloads | Supabase Storage, public bucket `downloads` (`qnow.apk`, `qnow-armv7.apk`) |
| Database | `supabase/migrations/*.sql` (all in one file: `supabase/schema.sql`) |
| Push sender | Edge Function `send-push` (`supabase/functions/send-push/index.ts`) |
| Demo data | `supabase/seed.sql` (loaded on the live project) |
| Database tests | `npm run db:test` (67 checks, runs on PGlite, no Docker) |

The app reads the project URL and publishable key from `lib/core/config.dart`
(defaults), so a plain `flutter run` talks to the live project. Use
`--dart-define-from-file=env/qnow.env` to point a build somewhere else.

## Demo accounts

Password for all: `qnow-demo-2026`

| Email | Role |
| --- | --- |
| `owner.pharmacie@qnow.test` | Business: Pharmacie El Amel (Bab Ezzouar), 1 queue |
| `owner.poste@qnow.test` | Business: Bureau de poste (Alger Centre), 2 queues |
| `owner.barber@qnow.test` | Business: Barber Shop (Hydra), 1 queue |
| `yacine@qnow.test`, `sara@qnow.test`, `amine@qnow.test` | Customers already in some queues |

Delete them before real users arrive (Authentication > Users).

## How things work

### Notifications

```
customer joins / business taps Call, Serve, Remove, Close
        │  (database functions, row-locked)
        ▼
public.notifications  ←─ text already in the customer's language (en/fr/ar)
        ├── Realtime ──► the open app: banner + system notification
        └── trigger _dispatch_push ──pg_net──► Edge Function send-push ──FCM HTTP v1──► phone
```

Customers get **Almost your turn** (2 people or fewer ahead), **It's your turn!**
(business taps Call/Next) and **Removed / Turn missed / Queue closed**.

Configuration (all set):

- Edge Function `send-push`, deployed with **Verify JWT off**.
- Function secrets: `PUSH_WEBHOOK_SECRET` (random) and `FCM_SERVICE_ACCOUNT`
  (the `qnow-77ce4` Firebase Admin SDK key, one line of JSON).
- Vault secrets: `qnow_functions_url` = `https://drkjmzbsvfnmwbwrddmk.supabase.co/functions/v1`,
  `qnow_push_secret` = same value as `PUSH_WEBHOOK_SECRET`, `qnow_anon_key` = publishable key.
- `android/app/google-services.json` from `qnow-77ce4` (git-ignored, present on this PC).

Check delivery:

```sql
select id, kind, push_status, push_error from public.notifications order by id desc limit 10;
```

| `push_status` / `push_error` | Meaning |
| --- | --- |
| `sent` | FCM accepted it |
| `skipped` / `no registered device` | That user's phone never registered (notifications refused, or app built without `google-services.json`) |
| `skipped` / `push not configured` | Vault secrets missing |
| `failed` / `...not a valid FCM registration token` | Stale token; it is deleted automatically |
| stays `pending` | Function not reached: check Vault URL, Verify JWT off, function logs |

### Password reset

The free plan can't customise auth emails without your own SMTP server, so the
app uses Supabase's default **Reset password** email. Its link redirects to
`com.qnow.app://reset-callback`, which opens the app on the phone (registered in
`AndroidManifest.xml` / `Info.plist`, allowed in Auth > URL Configuration). The
app then shows "Choose a new password". The link must be opened on the phone
that asked for it.

Email confirmation is **off** (Supabase's built-in mailer sends only a few emails
an hour). To turn it on: add an SMTP sender (Authentication > Emails > SMTP),
then set `enable_confirmations = true` in `supabase/config.toml` and run
`npx supabase config push`.

### Staying awake on the free plan

Supabase pauses Free projects after about a week without real requests. Two
independent pings keep it awake, plus normal app and website traffic:

| What | When | How |
| --- | --- | --- |
| `qnow-keep-alive` (pg_cron) | every 4 hours | the database calls its own REST API (`rpc/public_stats`) through the public gateway |
| GitHub Actions `Keep Supabase awake` | every 6 hours | `.github/workflows/keep-alive.yml` calls the same endpoint from outside, and re-enables itself so GitHub never switches it off for inactivity |

Other scheduled jobs:

| Job | When | What |
| --- | --- | --- |
| `qnow-nightly-maintenance` | 02:30 UTC daily | stale entries become no-shows, history older than 30 days deleted, ticket numbers reset |
| `qnow-cron-housekeeping` | 03:45 UTC Sundays | keeps one week of cron run history |

Check them:

```sql
select jobname, schedule, active from cron.job;
select j.jobname, d.status, d.start_time from cron.job_run_details d
  join cron.job j using (jobid) order by d.start_time desc limit 10;
select status_code, created from net._http_response order by id desc limit 5;  -- keep-alive answers (200)
```

The GitHub workflow runs from the default branch (`main`). Its runs are under
the repository's *Actions* tab; *Run workflow* triggers one by hand.

If a pause ever happens anyway, restore the project from the dashboard (one click).

### Map

The map uses CARTO's light basemap (OpenStreetMap data): **no API key is needed**,
and addresses come from the phone's built-in geocoder. CARTO's free tiles are meant
for non-commercial use; for a commercial launch, create a free MapTiler (or similar)
key and build with
`--dart-define=MAP_TILES_URL=https://api.maptiler.com/maps/streets-v2/{z}/{x}/{y}@2x.png?key=YOUR_KEY`.

### Website and APK

- Website: static files in `website/`, deployed with `firebase deploy --only hosting`.
  It shows live numbers from `public_stats()` (aggregate counts only).
- Firebase Hosting on the free plan refuses `.apk` files, so the APKs live in the
  public Supabase Storage bucket `downloads`.
- `bash tools/publish.sh` rebuilds the release APKs, uploads them and redeploys the site
  (`--site` for the site only).

## Rebuilding from scratch

1. **Supabase project.** New project (Frankfurt). Then either paste
   `supabase/schema.sql` in the SQL Editor, or:
   ```bash
   npm install
   npx supabase login
   npx supabase link --project-ref NEW_REF
   npx supabase db push
   npx supabase config push      # auth settings, redirect URLs
   ```
   Optional demo data: run `supabase/seed.sql` in the SQL Editor.
2. **Firebase.** In the Firebase console add an Android app `com.qnow.app`, put its
   `google-services.json` in `android/app/`, then *Project settings > Service
   accounts > Generate new private key*.
3. **Function and secrets.**
   ```bash
   npx supabase secrets set PUSH_WEBHOOK_SECRET=LONG_RANDOM_STRING
   npx supabase secrets set FCM_SERVICE_ACCOUNT="$(cat service-account.json)"
   npx supabase functions deploy send-push --no-verify-jwt
   ```
4. **Vault** (SQL Editor):
   ```sql
   select vault.create_secret('https://NEW_REF.supabase.co/functions/v1', 'qnow_functions_url');
   select vault.create_secret('LONG_RANDOM_STRING', 'qnow_push_secret');
   select vault.create_secret('sb_publishable_...', 'qnow_anon_key');
   ```
5. **App.** Update the defaults in `lib/core/config.dart` (or use `env/qnow.env`).
6. **Downloads bucket** (SQL Editor), then `bash tools/publish.sh`:
   ```sql
   insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
   values ('downloads', 'downloads', true, 52428800, array['application/vnd.android.package-archive']);
   ```

## Database design in short

- Accounts in **Supabase Auth**; `profiles` and `businesses` are created by a trigger at sign-up.
- **Row level security** everywhere: customers see their own entries, owners their own
  queues' entries; nobody writes `queue_entries` directly.
- Every queue action is a **database function that locks the queue row** (join, leave,
  call, serve, remove, walk-ins, close), so tickets, capacity and "one place per person"
  hold under concurrent use.
- Positions come from ticket numbers; each queue keeps live counters (`waiting_count`,
  `now_serving`, measured `minutes_per_person`, `avg_wait_minutes`, `served_today`).
- Account deletion is built in (required by Google Play).
