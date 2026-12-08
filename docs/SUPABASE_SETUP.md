# Setting up Supabase and notifications for QNow

This guide takes you from an empty Supabase account to a working app with push
notifications. Steps 1 to 4 give you a fully working app; step 5 adds push
notifications for when the app is closed.

Everything QNow needs lives in this repository:

| What | Where |
| --- | --- |
| Database (tables, security rules, queue logic, notifications) | `supabase/migrations/*.sql` |
| The same database as one file to paste | `supabase/schema.sql` (regenerate with `npm run db:schema`) |
| Demo data (3 businesses in Algiers, 3 customers) | `supabase/seed.sql` |
| Push sender (Edge Function) | `supabase/functions/send-push/index.ts` |
| Auth settings and the password-reset email | `supabase/config.toml`, `supabase/templates/recovery.html` |
| Database tests | `supabase/tests/*.test.sql`, run with `npm run db:test` |

---

## 1. Create the project

1. Go to <https://supabase.com/dashboard> and create a **new project** (the free
   plan is enough). Region: **Central EU (Frankfurt)** is the closest to Algeria.
2. Keep the database password somewhere safe.
3. Note the **project ref**: the `xxxxxxxx` in `https://xxxxxxxx.supabase.co`.

> The free plan allows two active projects. If you already have two (for
> example Rendeza and codm-hub), pause or delete one first in
> *Project settings > General*.

## 2. Create the database

Pick **one** of the two ways.

### Option A: paste one file (simplest)

1. Open *SQL Editor > New query*.
2. Paste the whole content of `supabase/schema.sql` and click **Run**.
   It should finish with "Success. No rows returned".
3. Optional demo data: new query, paste `supabase/seed.sql`, Run. Every demo
   account uses the password `qnow-demo-2026`:
   `owner.pharmacie@qnow.test`, `owner.poste@qnow.test`, `owner.barber@qnow.test`
   (businesses) and `yacine@qnow.test`, `sara@qnow.test`, `amine@qnow.test`
   (customers). Delete them before real users arrive.

Then set the Auth options by hand (Option B does this for you):

- *Authentication > Sign In / Providers > Email*: keep **Email** enabled and turn
  **Confirm email off** for now. Supabase's built-in mailer only sends a few
  emails an hour; turn confirmation back on once you add your own SMTP sender
  (*Authentication > Emails > SMTP Settings*).
- *Authentication > Sign In / Providers > Email*: **Minimum password length: 8**.
- *Authentication > Emails > Templates > Reset password*: replace the body with
  the content of `supabase/templates/recovery.html`. The app resets passwords
  with a **6-digit code**, so the email must contain `{{ .Token }}`.

### Option B: Supabase CLI

From the repository folder (Node.js installed):

```bash
npm install
npx supabase login
npx supabase link --project-ref YOUR_PROJECT_REF
npx supabase db push          # applies supabase/migrations
npx supabase config push      # auth settings + reset-password email
```

> **Careful:** this folder may still be linked to the old **Rendeza** project
> (`supabase/.temp/project-ref`). `supabase link` replaces that link; check the
> ref it prints before running `db push`.

Demo data with the CLI: paste `supabase/seed.sql` in the SQL editor (the CLI
only seeds local databases).

## 3. Connect the app

1. *Project settings > API Keys*: copy the **publishable key** (`sb_publishable_...`).
   The legacy `anon` key also works. Never put the `service_role`/secret key in the app.
2. Copy `env/qnow.env.example` to `env/qnow.env` and fill in:

   ```
   SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
   SUPABASE_ANON_KEY=sb_publishable_...
   ```

3. Run it: `flutter run --dart-define-from-file=env/qnow.env`
   (or pick the **QNow** launch configuration in VS Code).

## 4. Check that it works

- Sign up as a business (or `owner.pharmacie@qnow.test`), create a queue.
- On a second phone/emulator, sign up as a customer and join it.
- The business sees the person appear instantly; **Call** / **Serve** moves the line,
  and the customer's `#position` updates live.
- With the app open, the customer gets "Almost your turn" when 2 people or fewer
  are ahead, and "It's your turn!" when called. These are delivered through
  Supabase Realtime, so they already work without Firebase.

## 5. Push notifications when the app is closed

Push goes **database → Edge Function → Firebase Cloud Messaging → phone**.

### 5.1 Firebase (Android)

1. <https://console.firebase.google.com>: open your project (the old one was
   `mobdev-574e5`) or create one. Analytics is not needed.
2. *Project settings > General > Your apps > Add app > Android*.
   **Package name: `com.qnow.app`** (the app's id changed from the old
   `com.example.lab3c1`, so the old `google-services.json` no longer matches).
3. Download `google-services.json` and put it in `android/app/`.
   It is git-ignored. The build picks it up automatically.
4. *Project settings > Service accounts > Generate new private key*. This
   downloads a JSON file. **Keep it secret**: it can send pushes to all your users.

### 5.2 Edge Function and its secrets

Make up a long random string for the webhook secret, for example:

```bash
node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
```

Then (CLI linked to the project as in step 2B):

```bash
# bash / Git Bash
npx supabase secrets set PUSH_WEBHOOK_SECRET=PASTE_RANDOM_STRING
npx supabase secrets set FCM_SERVICE_ACCOUNT="$(cat path/to/service-account.json)"
npx supabase functions deploy send-push --no-verify-jwt
```

```powershell
# PowerShell
npx supabase secrets set PUSH_WEBHOOK_SECRET=PASTE_RANDOM_STRING
npx supabase secrets set "FCM_SERVICE_ACCOUNT=$(Get-Content path\to\service-account.json -Raw)"
npx supabase functions deploy send-push --no-verify-jwt
```

Without the CLI: *Edge Functions > Deploy a new function > Via editor*, name it
`send-push`, paste `supabase/functions/send-push/index.ts`, and turn **Verify JWT
off** in its settings. Add the two secrets under *Edge Functions > Secrets*.

### 5.3 Tell the database where the function is

SQL Editor, replace the two values and run once:

```sql
select vault.create_secret('https://YOUR_PROJECT_REF.supabase.co/functions/v1', 'qnow_functions_url');
select vault.create_secret('PASTE_RANDOM_STRING', 'qnow_push_secret');  -- same as PUSH_WEBHOOK_SECRET
```

To change a value later: `select vault.update_secret((select id from vault.secrets where name = 'qnow_push_secret'), 'NEW_VALUE');`

### 5.4 Test it

1. Rebuild and install the app (so it includes `google-services.json`), sign in,
   and allow notifications when asked.
2. Find your user id: `select id, email from auth.users;`
3. Send yourself a test, then close the app:

   ```sql
   insert into public.notifications (user_id, kind, title, body)
   values ('YOUR-USER-ID', 'your_turn', 'Test from QNow', 'Push works!');
   ```

4. Check the result:

   ```sql
   select id, push_status, push_error from public.notifications order by id desc limit 5;
   ```

| `push_status` / `push_error` | Meaning | Fix |
| --- | --- | --- |
| `sent` | Delivered to FCM | |
| `skipped` / `no registered device` | The phone never registered a token | App built without `google-services.json`, or notifications were refused; sign out and in again |
| `skipped` / `push not configured` | Vault secrets missing | Step 5.3 |
| `skipped` / `FCM_SERVICE_ACCOUNT secret missing` | Function secret missing | Step 5.2 |
| `failed` / `oauth 400 ...` | The service-account JSON is wrong | Re-create the key, set the secret again |
| `failed` / `SenderId mismatch` | `google-services.json` and the service account come from different Firebase projects | Use the same project for both |
| stays `pending` | The function was not reached | Check the URL in Vault, *Edge Functions > send-push > Logs*, and that Verify JWT is off |

## How notifications work

```
customer joins / business taps Call, Serve, Remove, Close
        │  (RPC in supabase/migrations/..._queue_logic.sql, row-locked)
        ▼
public.notifications  ←─ text already in the customer's language (en/fr/ar)
        │
        ├── Realtime ──► the app (open): banner + system notification
        │
        └── trigger _dispatch_push ──pg_net──► Edge Function send-push
                                                  │ FCM HTTP v1
                                                  ▼
                                            phone (app closed)
```

Alerts a customer gets:

- **Almost your turn**: once, when 2 people or fewer are ahead (only after the line moved).
- **It's your turn!**: when the business taps *Call* / *Next*.
- **Removed / Turn missed / Queue closed**: when the business removes them, marks
  a no-show, closes or deletes the queue.

A customer can mute alerts for one place in line ("We'll notify you" switch).
Pushes are skipped for muted entries and walk-ins, but they stay in the in-app inbox.

## What changed from the old database

The old project kept users in a `users` table with **plaintext passwords**, had
no row level security (anyone with the public key could read or delete every
table), deleted queues from the phone after 24 hours, and re-numbered positions
with one request per person. The new database:

- uses **Supabase Auth** for accounts; `profiles` and `businesses` are created by
  a trigger at sign-up, and passwords never touch our tables;
- has **row level security on every table**: customers only see their own
  entries, owners only their own queues' entries, and nobody can write
  `queue_entries` directly;
- moves every queue action into **database functions that lock the queue row**,
  so two people joining at the same moment cannot get the same place or overfill
  a queue, and a double tap on *Serve* does nothing;
- computes **positions from ticket numbers** (no re-numbering), and keeps live
  counters (`waiting_count`, `now_serving`, measured `minutes_per_person`,
  `avg_wait_minutes`, `served_today`) on each queue for the realtime screens;
- runs a **nightly clean-up** with pg_cron (stale entries become no-shows,
  history older than 30 days is deleted, ticket numbers restart);
- supports **account deletion** (required by Google Play).

The old data cannot be carried over safely (the passwords were stored in clear
text), so start from a fresh project. The Express server in `backend/` (on
Render) is no longer needed and was removed.

## Running the database tests locally

No Docker needed: the tests run on an in-memory Postgres (PGlite).

```bash
npm install
npm run db:test        # 67 checks: privileges, RLS, the whole queue and notification flow
npm run db:seed:check  # applies the seed and prints the queues
```
