# Setup guide

How to bring the platform up on **new** Supabase and Firebase projects, from
zero, and how to make sure you never lose access to them again. Follow the
steps in order. Every step says where each value goes.

Nothing here depends on the old projects. Their keys are dead to you, so ignore
any old URLs or keys you find in git history.

---

## 0. Before you start

### Use an email you control for every account

Create (or pick) a mailbox on **your own domain**, e.g. `admin@yourbrand.com`,
and use it to sign up for every service below. Do not use a personal or
university address: losing that mailbox is how accounts get lost. Fill in the
[accounts checklist](#10-accounts-and-access-checklist) as you go.

Turn on two-factor authentication everywhere and save the recovery codes in a
password manager (Bitwarden, 1Password...). Wherever a service allows it, add a
**second owner** (a trusted partner or a second address of yours).

### Install the tools

| Tool | Version | Why |
| --- | --- | --- |
| Node.js | 22 LTS | Supabase CLI (pinned in `package.json`), booking web app |
| Flutter | 3.38.5 (stable) | The owner/staff app |
| Docker Desktop | latest | Local Supabase (`npm run db:start`) and `npm run db:test` |
| Deno | 2.x (optional) | Running Edge Function tests locally |
| Git | any | |

Then, in the repository root:

```bash
npm install          # installs the pinned Supabase CLI
```

All `npx supabase ...` commands below use that pinned CLI.

---

## 1. Create the Supabase project

1. Go to <https://supabase.com>, sign up with your business email, and create an
   **organization** (e.g. "YourBrand"). In *Organization settings → Team*,
   invite your second owner as **Owner**.
2. Create a project:
   - Name: `yourbrand-prod`
   - Database password: click *Generate*, then **save it in your password
     manager immediately**. You need it for migrations and backups.
   - Region: the closest to your customers (for Algeria/France: *Central EU
     (Frankfurt)* or *West EU (Paris)* if offered).
3. When the project is ready, collect these values:

| Value | Where in the dashboard | Looks like |
| --- | --- | --- |
| Project URL | *Project Settings → Data API* | `https://abcdefghijklmnop.supabase.co` |
| Project ref | the part before `.supabase.co` | `abcdefghijklmnop` |
| Publishable key | *Project Settings → API Keys* | `sb_publishable_...` |
| Secret key | *Project Settings → API Keys* | `sb_secret_...` (keep secret) |

4. Create your local config files from the templates and fill them in:

```bash
cp .env.example .env                                   # CLI/ops values
cp env/app.env.example env/app.env                     # Flutter app (public values)
cp booking-web/.env.example booking-web/.env           # booking web app (public values)
cp supabase/functions/.env.example supabase/functions/.env   # Edge Function secrets
```

- `.env`: `SUPABASE_PROJECT_REF`, `SUPABASE_DB_PASSWORD`
- `env/app.env`: `SUPABASE_URL`, `SUPABASE_ANON_KEY` (the **publishable** key)
- `booking-web/.env`: `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` (publishable key)

These files are git-ignored. Never put the **secret** key in `env/app.env` or
`booking-web/.env`: anything there ships inside the app or website.

---

## 2. Link the CLI, run the migrations

```bash
npx supabase login                                   # opens the browser once
npx supabase link --project-ref <your-project-ref>   # asks for the DB password
npx supabase db push                                 # applies every migration in supabase/migrations
```

`db push` creates the whole database: tables, row level security, the
availability engine, booking functions, reminders queue and the cron
schedule. Run it again whenever new migration files are added.

**Do not run `seed.sql` on production.** It creates demo businesses and demo
logins with a public password. Use it only locally (`npm run db:reset`) or on a
separate staging project.

**Never change tables in the dashboard.** Every change is a new file made with
`npx supabase migration new <name>`, committed, then `db push`ed. That is what
lets you rebuild everything from the repo.

### Make yourself platform admin

After you have signed up in the app (step 8), run this once in *SQL Editor*:

```sql
insert into public.platform_admins (user_id)
select id from auth.users where email = 'admin@yourbrand.com';
```

Platform admins can see every business and change subscriptions (plan, trial
end, status). Until a payment provider is connected, this is how you activate
a paying customer:

```sql
update public.subscriptions
   set plan_id = 'team', status = 'active', trial_ends_at = null,
       current_period_start = now(), current_period_end = now() + interval '1 month',
       provider = 'manual'
 where business_id = (select id from public.businesses where slug = 'their-slug');
```

Define your real plans first (the migration only creates the `trial` plan):

```sql
insert into public.plans (id, name, price_cents, currency, max_staff,
                          max_appointments_per_month, max_messages_per_month, sort_order)
values ('solo', 'Solo', 150000, 'DZD', 1, 500, 500, 1),
       ('team', 'Team', 350000, 'DZD', 5, 2000, 2000, 2);
```

---

## 3. Configure Auth (sign-in, emails)

Sign-in is **email + password**. New accounts confirm their email with a
6-digit code, and password resets use a code too, so no deep links or
redirect URLs are needed in the app. Phone (SMS) sign-in is not used.

1. **Email sending (required).** Supabase's built-in mailer only sends to your
   own team's addresses, so real users would never get their codes. Create an
   account with an email provider (e.g. Resend, Brevo, SendGrid), verify your
   domain there, and get its SMTP credentials. Put them in `.env`:
   `SMTP_HOST`, `SMTP_USER`, `SMTP_PASS`, `SMTP_SENDER_EMAIL`, `SMTP_SENDER_NAME`.
2. In `supabase/config.toml`, scroll to the end and uncomment the
   `[remotes.production]` blocks. Set `project_id` to your project ref and
   `site_url` / `additional_redirect_urls` to your booking site URL (step 6).
3. Push the Auth configuration (email confirmation, password rules, the code
   email templates in `supabase/templates/`, SMTP):

```bash
npm run config:push
```

4. Check it in the dashboard: *Authentication → Sign In / Providers*: Email
   enabled and *Confirm email* on. *Authentication → Emails*: the templates
   show a 6-digit code. *Authentication → SMTP*: your provider is set.

---

## 4. Firebase (push notifications to owners and staff only)

Firebase is used **only** for push notifications to the owner/staff app
("New booking", "Booking cancelled"). Customers get SMS, WhatsApp or email.
You can skip this step and launch without push: leave `PUSH_ENABLED=false`.

### 4.1 Choose the app ID first

Android and iOS apps are registered in Firebase by their ID, and the stores
reject the current placeholder `com.example.lab3c1`. Pick your final ID, e.g.
`com.yourbrand.bookings`, and change it before registering:

- `android/app/build.gradle.kts`: `namespace` and `applicationId`
- `android/app/src/main/kotlin/com/example/lab3c1/MainActivity.kt`: move the
  file to `kotlin/com/yourbrand/bookings/` and change its `package` line
- iOS: open `ios/Runner.xcworkspace` in Xcode → *Runner* target →
  *Signing & Capabilities* → *Bundle Identifier*
- The display name lives in `android/app/src/main/res/values*/strings.xml` and
  `ios/Runner/Info.plist` (`CFBundleDisplayName`)

### 4.2 Create the project and register the apps

1. <https://console.firebase.google.com> → *Add project* (Google Analytics not
   needed). Then *Project settings → Users and permissions*: add your second
   owner as **Owner**.
2. *Add app → Android*, with your package name. Download
   `google-services.json` and put it at **`android/app/google-services.json`**.
3. *Add app → iOS*, with your bundle ID. Download `GoogleService-Info.plist`,
   then in Xcode drag it into the **Runner** folder (check "Copy items" and the
   Runner target).
4. iOS only: create an APNs key in your Apple Developer account
   (*Certificates, IDs & Profiles → Keys → +*, enable *Apple Push Notifications
   service*), download the `.p8` and upload it in Firebase *Project settings →
   Cloud Messaging → Apple app configuration*. In Xcode, add the capabilities
   *Push Notifications* and *Background Modes → Remote notifications*.
5. Server key for sending: *Project settings → Service accounts → Generate new
   private key*. Put the whole JSON **on one line** in
   `supabase/functions/.env` as `FCM_SERVICE_ACCOUNT_JSON=...` and set
   `PUSH_PROVIDER=fcm`. Save the file in your password manager, then delete the
   downloaded copy.
6. In `env/app.env` set `PUSH_ENABLED=true`.

All three Firebase files are git-ignored. Without `google-services.json` the
Android app still builds, just without push.

---

## 5. Deploy the Edge Functions and start the reminder schedule

1. Fill `supabase/functions/.env`:
   - `APP_ENV=production` (an unconfigured channel then fails loudly instead
     of "sending" to the console)
   - `PUBLIC_BOOKING_URL=https://book.yourbrand.com` (step 6)
   - `CRON_SECRET`: generate one:
     `node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"`
   - Providers. Until you pick one, SMS/WhatsApp stay `disabled` in production.
     - **Twilio** (SMS and WhatsApp): `SMS_PROVIDER=twilio`,
       `WHATSAPP_PROVIDER=twilio`, `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`,
       and `TWILIO_SMS_FROM` (or `TWILIO_MESSAGING_SERVICE_SID`),
       `TWILIO_WHATSAPP_FROM`. Delivery receipts come back automatically to the
       `message-status` function.
     - **WhatsApp** needs Meta business verification and **approved templates**
       for messages you send first. Start this early; approval can take days.
       Create one template per message type and language with variables
       {{1}} customer, {{2}} business, {{3}} service, {{4}} date, {{5}} time,
       {{6}} link, then map them in `TWILIO_WHATSAPP_TEMPLATES`.
     - **Email** reminders: `EMAIL_PROVIDER=resend`, `RESEND_API_KEY`,
       `EMAIL_FROM="YourBrand <no-reply@yourbrand.com>"`.
     - Another provider (e.g. a local SMS gateway): see "Messaging providers"
       in the README.
2. Upload the secrets and deploy:

```bash
npx supabase secrets set --env-file supabase/functions/.env
npx supabase functions deploy
```

3. Give the cron job the URL and the shared secret. In *SQL Editor*:

```sql
select vault.create_secret('https://<your-project-ref>.supabase.co', 'project_url');
select vault.create_secret('<the same value as CRON_SECRET>', 'cron_secret');
```

4. Check the schedule runs (wait a minute or two):

```sql
select jobname, schedule from cron.job;
select status, return_message, start_time
  from cron.job_run_details order by start_time desc limit 5;
```

`succeeded` means pg_cron called the function. The function's own logs are in
*Edge Functions → dispatch-reminders → Logs*.

---

## 6. Deploy the booking web app

It is a static site in `booking-web/`. Cloudflare Pages and Netlify both work
(`public/_redirects` and `public/_headers` are already set up for them).

- Root directory: `booking-web`
- Build command: `npm ci && npm run build`
- Output directory: `dist`
- Environment variables: `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`
  (publishable key), optionally `VITE_SENTRY_DSN`
- Custom domain: e.g. `book.yourbrand.com`

Then make sure the same URL is used everywhere: `PUBLIC_BOOKING_URL` in
`env/app.env` and `supabase/functions/.env` (re-run `secrets set`), and
`site_url` in `[remotes.production.auth]` (re-run `npm run config:push`).

---

## 7. Build the app

```bash
flutter pub get
flutter run --dart-define-from-file=env/app.env
```

For the Play Store:

1. Create an upload key once and **back it up in your password manager**. If
   it is lost you can no longer update the app:
   `keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
2. Configure release signing as described in
   <https://docs.flutter.dev/deployment/android#sign-the-app> (the keystore and
   `key.properties` are git-ignored).
3. `flutter build appbundle --dart-define-from-file=env/app.env`

---

## 8. Check it all works with a test booking

1. In the app: *Create account* with your email → enter the 6-digit code →
   onboarding (pick a type, fill details, hours) → you see your booking link.
2. Run the platform-admin SQL from step 2 for your user.
3. On your phone's browser, open the booking link, pick a service and a time,
   and book with your own phone number (or email) as a customer.
4. In the app, the booking appears under *Today*/*Calendar* (and as a push
   notification if Firebase is set up).
5. Within about a minute the confirmation message is sent. Check:

```sql
select kind, channel, status, attempts, last_error, scheduled_for
  from public.reminders order by created_at desc limit 10;
```

   `sent` or `delivered` is good. `failed` shows why in `last_error` (also
   visible in the appointment sheet in the app).
6. Open the link in the message: confirm, reschedule, then cancel. The app
   shows each change.
7. Book something two and a half hours ahead and check the 2-hour reminder
   arrives on time.

---

## 9. Backups

The free Supabase plan has no downloadable backups (paid plans add daily
ones). The repository includes a nightly GitHub Actions backup:

1. In GitHub: *Settings → Secrets and variables → Actions → New repository secret*
   - `SUPABASE_DB_URL`: Supabase *Connect → Session pooler* connection string,
     with your database password filled in
   - `BACKUP_PASSPHRASE`: a long random passphrase, saved in your password manager
2. *Actions → Nightly database backup → Run workflow* once to check it works.
3. Every week or so, download the newest artifact and copy it somewhere you own
   (an external drive or cloud storage you control). Artifacts expire after 30 days.

Restoring into a fresh project:

```bash
gpg -d db-backup-YYYYMMDD.tar.gz.gpg | tar -xz        # asks for the passphrase
npx supabase db push --db-url "<new project connection string>"   # schema from migrations
# The migrations add the 'trial' plan; the backup has it too.
psql "<new project connection string>" -c "truncate public.plans cascade"
psql "<new project connection string>" -f backup/data.sql         # your data, including user accounts
```

Then redo the Vault secrets from step 5 (they are not in the backup) and
re-deploy the Edge Functions.

---

## 10. Accounts and access checklist

Fill this in, keep a copy in your password manager, and review it twice a
year. The goal: no account depends on one person or one mailbox.

| Service | Used for | Login email | 2FA on | Second owner | Recovery codes stored in | Who pays |
| --- | --- | --- | --- | --- | --- | --- |
| Domain registrar | yourbrand.com, email, booking domain | | | | | |
| Business mailbox | the email that owns everything below | | | | | |
| Password manager | all secrets below | | | (emergency access) | | |
| GitHub | code, CI, backups | | | | | |
| Supabase | database, auth, functions | | | | | |
| Firebase / Google Cloud | push notifications | | | | | |
| Twilio (or other SMS/WhatsApp) | customer messages | | | | | |
| Meta Business (WhatsApp) | WhatsApp sender and templates | | | | | |
| Email provider (Resend...) | auth codes, email reminders | | | | | |
| Cloudflare Pages / Netlify | booking website | | | | | |
| Google Play Console | Android app | | | | | |
| Apple Developer | iOS app | | | | | |
| Sentry (optional) | error reports | | | | | |

Secrets to keep in the password manager, never in git:

- [ ] Supabase database password
- [ ] Supabase secret key (`sb_secret_...`)
- [ ] `CRON_SECRET`
- [ ] Firebase service account JSON
- [ ] APNs `.p8` key (iOS)
- [ ] Twilio auth token, email provider API key / SMTP password
- [ ] Android upload keystore file and its passwords
- [ ] `BACKUP_PASSPHRASE`
- [ ] Recovery codes for every account above

Where backups live:

- [ ] Nightly encrypted dump: GitHub Actions artifacts (30 days)
- [ ] Monthly copy kept at: ____________________
