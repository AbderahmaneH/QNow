# Setup guide (Rendeza)

How to bring the platform up on **new** Supabase and Firebase projects, from
zero, and how to make sure you never lose access to them again.

- **First time?** Do [Quick start: test on your Android phone](#quick-start-test-on-your-android-phone)
  below. It is the shortest path to a working app (about an hour) and skips
  everything optional.
- **Going live** with real customers: then do the numbered sections 0–10.

Nothing here depends on the old projects. Their keys are dead to you, so ignore
any old URLs or keys you find in git history.


---

## Quick start: test on your Android phone

What you will have at the end: the Rendeza app on your phone talking to your
own Supabase project, a public booking page on the internet, and booking
messages visible in the logs (or arriving on your WhatsApp with step Q7).

Commands are for **PowerShell**, run from the repository folder
(`C:\Users\ACER\Documents\GitHub\MobDevProject`).

### Q1. Create the Supabase project (10 min)

1. Go to <https://supabase.com>, *Start your project*, sign up. **Use the email
   you will keep** (see section 0): during this test, sign-in codes can only be
   sent to this address.
2. *New project*: name `rendeza`, generate a database password and **save it in
   your password manager**, region *Central EU (Frankfurt)*. Wait until it is ready.
3. Note four values:
   - **Project URL**: *Project Settings → Data API*, e.g. `https://abcdefghijklmnop.supabase.co`
   - **Project ref**: the `abcdefghijklmnop` part
   - **Publishable key**: *Project Settings → API Keys*, starts with `sb_publishable_`
   - **Database password**: from step 2

### Q2. Create the database (5 min)

```powershell
npm install
npx supabase login
npx supabase link --project-ref abcdefghijklmnop     # your ref; asks for the DB password
npx supabase db push                                 # answer Y
```

This creates every table, rule and function. If it stops with an error, copy
the error message and send it to me.

### Q3. Turn on 6-digit email codes (5 min)

1. Open `supabase/config.toml`, go to the very end and remove the `# ` in front
   of these lines (leave the SMTP block commented for now):

```toml
[remotes.production]
project_id = "abcdefghijklmnop"

[remotes.production.auth]
site_url = "https://book.example.com"
additional_redirect_urls = ["https://book.example.com"]
```

   Put your project ref in `project_id`. Leave the URLs as they are for now
   (the app does not use them).
2. Push it:

```powershell
npm run config:push                                  # answer Y
```

3. Check in the dashboard: *Authentication → Emails → Confirm signup* now shows
   an email with a `{{ .Token }}` code. If not, paste the content of
   `supabase/templates/confirmation.html` there, and
   `supabase/templates/recovery.html` into *Reset password*.

Supabase's built-in mailer only sends to members of your Supabase account, and
only a few emails per hour. That is fine for this test: sign up in the app with
the **same email** as your Supabase account. Real users need your own SMTP
(section 3).

### Q4. Deploy the server functions (10 min)

```powershell
Copy-Item supabase\functions\.env.example supabase\functions\.env
node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
```

Open `supabase/functions/.env` and set:

- `APP_ENV=development` (messages are written to the logs instead of being sent)
- `CRON_SECRET=` the long random value the `node` command printed
- leave `PUBLIC_BOOKING_URL` for now (Q5 sets it)

Then:

```powershell
npx supabase secrets set --env-file supabase\functions\.env
npm run functions:deploy
```

In the dashboard, *SQL Editor → New query*, run this with your ref and your
CRON_SECRET:

```sql
select vault.create_secret('https://abcdefghijklmnop.supabase.co', 'project_url');
select vault.create_secret('PASTE-YOUR-CRON-SECRET', 'cron_secret');
```

### Q5. Put the booking page online (10 min)

```powershell
Copy-Item booking-web\.env.example booking-web\.env
```

In `booking-web/.env` set `VITE_SUPABASE_URL` (Project URL) and
`VITE_SUPABASE_ANON_KEY` (publishable key). Then:

```powershell
cd booking-web
npm install
npm run build
cd ..
```

1. Create a free account at <https://app.netlify.com> (same email).
2. Open <https://app.netlify.com/drop> and drag the folder `booking-web\dist`
   onto the page. You get an address like `https://cheerful-otter-123.netlify.app`.
   (*Site configuration → Change site name* lets you pick e.g.
   `rendeza-test.netlify.app`.)
3. Put that address in `supabase/functions/.env` as
   `PUBLIC_BOOKING_URL=https://rendeza-test.netlify.app` and run again:

```powershell
npx supabase secrets set --env-file supabase\functions\.env
```

### Q6. Install the app on your phone (15 min)

1. App settings:

```powershell
Copy-Item env\app.env.example env\app.env
```

   In `env/app.env` set `SUPABASE_URL`, `SUPABASE_ANON_KEY` (publishable key)
   and `PUBLIC_BOOKING_URL` (your Netlify address). Keep `PUSH_ENABLED=false`.
2. Once only: `flutter doctor --android-licenses`, answering `y` to each question.
3. On the phone: *Settings → About phone →* tap *Build number* 7 times
   (developer mode), then *Settings → System → Developer options →* turn on
   *USB debugging*. Plug the phone into the PC and accept the "Allow USB
   debugging" prompt on the phone.
4. `flutter devices` should list your phone. Then:

```powershell
flutter run --release --dart-define-from-file=env\app.env
```

   The first build takes several minutes; the app stays installed afterwards.
   No cable? Run `flutter build apk --release --dart-define-from-file=env\app.env`,
   copy `build\app\outputs\flutter-apk\app-release.apk` to the phone and open
   it, allowing "install unknown apps" when asked.
5. In the app: *Create account* with your Supabase email → type the 6-digit
   code from the email → pick a business type, fill in the details and hours →
   *Create my business*. Your booking link is shown: tap *Share* to send it to
   yourself.
6. Open the link in the phone's browser, book something for tomorrow, and
   choose *WhatsApp* or *SMS* for reminders.
7. Back in the app, pull down on *Today* or *Calendar*: the booking is there.
   Tap it to see its messages (confirmation, 24 h and 2 h reminders).
8. In the dashboard, *Edge Functions → dispatch-reminders → Logs*: within a
   minute, a line "console provider: message not sent (development)" shows the
   confirmation text. That proves the whole chain works.

### Q7. (Optional) Receive the messages on WhatsApp with Twilio

Twilio is **not free**: a new account gets about $15 of trial credit, which is
enough for testing. The trial only sends to your own verified numbers, adds
"Sent from a Twilio trial account", and SMS may be limited to your sign-up
country. The **WhatsApp Sandbox** is the easiest way to test from Algeria.

1. Sign up at <https://www.twilio.com/try-twilio> and verify your phone number.
2. *Console → Messaging → Try it out → Send a WhatsApp message*. From your
   phone's WhatsApp, send the `join <two-words>` message shown there to
   **+1 415 523 8886**.
3. Copy *Account SID* and *Auth Token* from the Console home page into
   `supabase/functions/.env`:

```
WHATSAPP_PROVIDER=twilio
TWILIO_ACCOUNT_SID=AC...
TWILIO_AUTH_TOKEN=...
TWILIO_WHATSAPP_FROM=+14155238886
```

4. Run `npx supabase secrets set --env-file supabase\functions\.env`.
5. Book again choosing *WhatsApp* and your number: the confirmation arrives on
   WhatsApp. The sandbox only delivers to phones that sent "join" in the last
   24 hours; send it again if messages stop.

Production WhatsApp needs your own approved sender and templates (section 5),
and each message is billed by Meta and Twilio.

### Managing subscriptions (by hand for now)

New businesses get a 14-day trial. To activate a paying customer, use the SQL
in section 2 ("Make yourself platform admin" and the `update public.subscriptions`
example).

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
| Docker Desktop | latest (optional) | Local Supabase (`npm run db:start`) and `npm run db:test`; not needed to deploy |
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

### 4.1 The app ID

The app is **Rendeza**, Android package `com.rendeza.app` (the iOS bundle ID is
set the same, for later). Register Firebase with exactly this ID. The display
name lives in `android/app/src/main/res/values*/strings.xml`. Before
publishing, check the name is free as a trademark in your markets (e.g. INAPI
in Algeria, the WIPO Global Brand Database) and on the Play Store, and buy the
domain.

### 4.2 Create the project and register the apps

1. <https://console.firebase.google.com> → *Add project* (Google Analytics not
   needed). Then *Project settings → Users and permissions*: add your second
   owner as **Owner**.
2. *Add app → Android*, with your package name. Download
   `google-services.json` and put it at **`android/app/google-services.json`**.
3. iOS (later; not needed for an Android-only launch): *Add app → iOS*, with your bundle ID. Download `GoogleService-Info.plist`,
   then in Xcode drag it into the **Runner** folder (check "Copy items" and the
   Runner target).
4. iOS only (later): create an APNs key in your Apple Developer account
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
npm run functions:deploy        # bundles on Supabase's side: no Docker needed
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
| Apple Developer (later) | iOS app | | | | | |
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
