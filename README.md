# Rendeza: bookings and reminders for small service businesses

A multi-business booking platform sold as a monthly subscription to barbers,
salons, clinics, tutors, mechanics and other appointment-based businesses.

- **Customers** book from a link (no app, no account), get a confirmation and
  reminders by WhatsApp, SMS or email, and can confirm, cancel or reschedule
  from the link in those messages.
- **Owners and staff** run their day in the app: today's schedule, calendar,
  customers, services, team hours, and a dashboard with no-show rate and a
  revenue estimate.
- **You** (the platform operator) manage plans and subscriptions.

English, French and Arabic (right-to-left) throughout.

> First run on a phone? Follow **[SETUP.md → Quick start](SETUP.md#quick-start-test-on-your-android-phone)**.
> Going live? The rest of [SETUP.md](SETUP.md).

## Architecture

```
 Customers (browser)              Owners & staff (Android / iOS / web)
        │                                       │
  booking-web/  (static site)            Flutter app  (lib/)
        │  HTTPS                                │  supabase_flutter (user JWT)
        ▼                                       ▼
 ┌──────────────────────── Supabase ─────────────────────────┐
 │ Edge Functions (supabase/functions/)    Auth (email+code)   │
 │  public-booking    manage-booking       PostgREST + RLS     │
 │  dispatch-reminders  message-status     Postgres 17         │
 │            │  service role               (supabase/migrations)
 │            ▼                                                │
 │  RPCs: availability, booking, reminders queue, dashboard    │
 │  pg_cron ── every minute ──► dispatch-reminders             │
 └────────────────────────────────────────────────────────────┘
        │ SMS / WhatsApp / email                │ push
        ▼                                       ▼
   Twilio, Resend, … (swappable)         Firebase Cloud Messaging
```

- **One source of truth for rules.** Availability, double-booking prevention,
  plan limits and reminder scheduling live in the database, so the app, the
  booking page and the reminder worker can never disagree.
- **Tenant isolation** is enforced by row level security on every table, plus
  `(business_id, id)` composite foreign keys so no row can reference another
  business's data. The browser never talks to the database directly: public
  pages go through Edge Functions that validate input and rate-limit.
- **Double booking is impossible** at the database level: an exclusion
  constraint on *staff × buffered time range* (`btree_gist`).
- **Times** are stored in UTC and computed in each business's timezone with
  Postgres' timezone data, so daylight-saving days are handled.
- **Firebase** is used only for push notifications to owners and staff.
  Everything else (auth, data, background jobs, functions) is Supabase.

## Repository layout

| Path | What |
| --- | --- |
| `lib/` | Flutter owner/staff app (Cubits, repositories, gen-l10n translations in `lib/l10n/`) |
| `test/` | Flutter tests |
| `booking-web/` | Customer booking page and manage links (Vite + Preact + TypeScript) |
| `supabase/migrations/` | The whole database as versioned SQL migrations |
| `supabase/tests/` | pgTAP database tests |
| `supabase/seed.sql` | Demo data for local development (6 businesses) |
| `supabase/functions/` | Edge Functions (Deno) and their tests |
| `supabase/templates/` | Auth email templates (6-digit codes, en/fr/ar) |
| `supabase/config.toml` | Local Supabase + Auth settings; production overrides at the end |
| `tools/db-test-lite/` | Runs migrations and pgTAP tests without Docker (PGlite) |
| `.github/workflows/` | CI and nightly encrypted database backups |

## Local development

Prerequisites: Node 22, Flutter 3.38.5, Docker Desktop.

```bash
npm install                     # pinned Supabase CLI
npm run db:start                # local Supabase: applies migrations + seed.sql
                                # prints the local URL and keys
cp env/app.env.example env/app.env                 # put the local URL + publishable key in it
cp booking-web/.env.example booking-web/.env       # same
cp supabase/functions/.env.example supabase/functions/.env
npm run functions:serve         # Edge Functions on http://127.0.0.1:54321/functions/v1

cd booking-web && npm install && npm run dev       # http://127.0.0.1:5173/salon-karim
flutter run --dart-define-from-file=env/app.env    # the app
```

Demo logins from `seed.sql` (password `password123`): `owner.barber@demo.test`,
`owner.salon@demo.test`, `owner.clinic@demo.test`, `owner.tutor@demo.test`,
`owner.garage@demo.test`, `owner.paris@demo.test`, `staff.barber@demo.test`,
`admin@demo.test`. Auth emails (codes) appear in Mailpit at
<http://127.0.0.1:54324>. Messages are logged by the `console` provider in the
`functions:serve` output.

The reminder worker runs every minute through pg_cron once the local Vault
secrets point to your functions (seed.sql sets them for
`http://host.docker.internal:54321`). To run it by hand:

```bash
curl -X POST http://127.0.0.1:54321/functions/v1/dispatch-reminders -H "x-cron-secret: local-dev-cron-secret"
```

## Environment variables

Every variable is listed, with where it goes, in **[`.env.example`](.env.example)**.
There are four files, all git-ignored:

| File | Contents | Visibility |
| --- | --- | --- |
| `env/app.env` | Supabase URL + publishable key, booking URL, push/Sentry switches | compiled into the app: public only |
| `booking-web/.env` | Supabase URL + publishable key, Sentry DSN | shipped to browsers: public only |
| `supabase/functions/.env` | provider credentials, `CRON_SECRET`, FCM service account | secret; `supabase secrets set` |
| `.env` | project ref, DB password, SMTP for `config:push` | secret; your machine only |

## Database changes

The database is defined only by `supabase/migrations/`. Never edit tables in
the dashboard.

```bash
npx supabase migration new add_something    # write SQL in the new file
npm run db:reset                            # rebuild local DB from scratch + seed
npm run db:test                             # pgTAP suites
npm run db:push                             # apply to the linked (production) project
```

Rules every migration follows (see the header of `20261024000100_foundation.sql`):
RLS on every new table, explicit `revoke ... from anon, authenticated` and
explicit grants, `security definer` functions with `set search_path = ''`,
and `business_id` on tenant data. `supabase/tests/00_structure.test.sql`
fails CI if any of these is forgotten.

## Tests

| Command | What it covers |
| --- | --- |
| `npm run db:test` | 147 pgTAP assertions: RLS isolation for every table and role, double booking, availability (incl. DST), public booking and manage links, reminders and retries, onboarding, plan limits, dashboard, schedule RPCs. Needs Docker. |
| `npm run db:test:lite` | The same migrations, seed and tests in an in-memory Postgres, no Docker (~30 s) |
| `cd supabase/functions && deno task test` | 41 tests: message templates (3 languages), DST formatting, validation, phone normalisation, providers, dispatcher retries/quota/push, routing, CORS, webhook signatures |
| `cd booking-web && npm test` | 24 tests: timezone/DST formatting, translations, booking and manage flows, RTL |
| `flutter test` | 35 tests: business clock across DST, phone normalisation, models, auth/session/calendar cubits, translations and plurals, RTL layout |

CI (`.github/workflows/ci.yml`) runs all of them on every push and pull request.

## Deployment

See [SETUP.md](SETUP.md). In short: `npm run db:push`, `npm run config:push`,
`npx supabase secrets set --env-file supabase/functions/.env`,
`npm run functions:deploy`, deploy `booking-web/` to Cloudflare Pages or
Netlify, build the app with `--dart-define-from-file=env/app.env`.

## Monitoring

- **Errors:** set `SENTRY_DSN` (functions), `VITE_SENTRY_DSN` (booking site) and
  `SENTRY_DSN` in `env/app.env` (app) to report errors to Sentry. No personal
  data is sent.
- **Logs:** Supabase dashboard → *Edge Functions → Logs* (one JSON line per
  event, never containing phone numbers, emails or tokens) and *Integrations → Cron* for the schedule.
- **Messages:** every send attempt is in `reminder_attempts`; failures are
  shown to owners on the dashboard and in each appointment. As platform admin:

```sql
-- Failed messages in the last day, by error
select last_error, channel, count(*) from public.reminders
 where status = 'failed' and updated_at > now() - interval '1 day'
 group by 1, 2 order by 3 desc;

-- Is the queue draining? (should be ~0 when the worker runs)
select count(*) from public.reminders where status = 'queued' and next_attempt_at < now() - interval '5 minutes';

-- Did the cron job run?
select status, return_message, start_time from cron.job_run_details order by start_time desc limit 10;
```

## Messaging providers

Providers sit behind one interface (`supabase/functions/_shared/messaging/types.ts`):

```ts
interface MessageProvider {
  readonly name: string;
  send(message: OutboundMessage): Promise<SendResult>;  // ok + provider id, or error + retryable
}
```

Included: `console` (development), `twilio` (SMS and WhatsApp, with approved
templates and delivery receipts), `resend` (email), `fcm` (push). To add one,
for example a local SMS gateway, write `messaging/<name>.ts` implementing the
interface, add a `case` in `messaging/registry.ts`, and set
`SMS_PROVIDER=<name>`. Retries, quotas, logging and templates already work
around it.

## Translations

- App: `lib/l10n/app_{en,fr,ar}.arb` (Flutter gen-l10n; run `flutter gen-l10n`
  after editing, CI checks the generated files are current).
- Booking site: `booking-web/src/i18n.ts`.
- Customer messages: `supabase/functions/_shared/messaging/templates.ts`.
- Auth emails: `supabase/templates/*.html`.

Tests fail if a key is missing in one language or placeholders differ.

## History

This repository started as *QNow*, a walk-in queue app (Flutter + a Node/Express
backend on Render + a hand-built Supabase database + Firebase). Those cloud
accounts were lost; the queue product was replaced by this booking platform
and the old backend removed. Old Supabase/Firebase identifiers remain in git
history (commits before `9ed2722`) and belong to projects no longer under
your control. They are not used anywhere.
