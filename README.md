<p align="center">
  <img src="docs/images/banner.png" alt="QNow: skip the line, keep your place" width="100%">
</p>

<p align="center">
  <a href="https://qnow-77ce4.web.app"><b>Website</b></a> ·
  <a href="https://drkjmzbsvfnmwbwrddmk.supabase.co/storage/v1/object/public/downloads/qnow.apk?download=qnow.apk"><b>Download the Android app</b></a> ·
  <a href="https://abderahmaneh.github.io/my-portfolio/work/qnow/"><b>Case study</b></a>
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.38-02569B?logo=flutter&logoColor=white">
  <img alt="Supabase" src="https://img.shields.io/badge/Supabase-Postgres%20·%20Auth%20·%20Realtime-3ECF8E?logo=supabase&logoColor=white">
  <img alt="Firebase Cloud Messaging" src="https://img.shields.io/badge/Push-Firebase%20Cloud%20Messaging-FFCA28?logo=firebase&logoColor=black">
  <img alt="Languages" src="https://img.shields.io/badge/Languages-English%20·%20Français%20·%20العربية-2BB0A3">
  <img alt="Android" src="https://img.shields.io/badge/Android-7%2B-3DDC84?logo=android&logoColor=white">
</p>

---

**QNow replaces the physical line.** A pharmacy, post office or barber opens a
queue for each counter and serves people one by one. Customers find queues
nearby on a map, join from their phone, watch their place move in real time and
get a notification when their turn is near, so they can wait anywhere instead
of standing in line.

<p align="center">
  <img src="docs/images/app-screens.png" alt="QNow screens: welcome, nearby queues on a map, your place in line, your queues, the live waiting list, and the app in Arabic" width="100%">
</p>

## What it does

### For customers
- **Find** queues around you on a map, with how many people are waiting and the estimated wait.
- **Join** with one tap (up to three queues at once). Your ticket shows your number, people ahead and a progress bar.
- **Wait anywhere.** Your position updates live as the counter serves people.
- **Get called:** a notification when two people or fewer are ahead, and another when it's your turn. Works with the app closed.
- Directions and a call button for each place, and an inbox of past alerts.

### For businesses
- Several queues per business, each with its own capacity and pace.
- A **live waiting list**: *Call* the first person, *Serve* them, get the *Next* one ready, mark no-shows, remove people.
- **Walk-ins** without the app join the same line.
- Honest numbers: people waiting, the real average wait of the day, the measured pace, served today.
- Pause new arrivals, or close the queue and release everyone with a notification.

### For everyone
- English, French and Arabic, with a full right-to-left layout, switchable at any time.
- Email accounts, password reset by a link that opens the app, account deletion.

## The website

A presentation site with the APK download, in the same three languages, with a
live counter of open queues read from the database.
**[qnow-77ce4.web.app](https://qnow-77ce4.web.app)**

| | |
| --- | --- |
| ![Website hero: a queue ticket counting down](docs/images/website-hero.jpg) | ![Website business section](docs/images/website-business.jpg) |
| ![The same sentence in French, English and Arabic](docs/images/website-languages.jpg) | The hero ticket counts down **#4 → #1 → "It's your turn"** while the line of people steps forward. The rest of the page walks through a visit, the business side and the install steps. Plain HTML, CSS and JavaScript, no framework. |

## How it works

```mermaid
flowchart LR
  subgraph Phone["Flutter app (Bloc)"]
    C[Customer screens]
    B[Business screens]
  end
  subgraph Supabase
    A[Auth]
    DB[(Postgres<br/>RLS + row-locked RPCs)]
    RT[Realtime]
    N[notifications table]
    F[Edge Function<br/>send-push]
    CR[pg_cron<br/>maintenance + keep-alive]
  end
  FCM[Firebase Cloud Messaging]

  C -- join / leave --> DB
  B -- call / serve / walk-in --> DB
  DB -- live positions --> RT --> C & B
  DB -- alert in the user's language --> N
  N -- Realtime --> C
  N -- trigger + pg_net --> F --> FCM -- push --> C
  CR --> DB
```

- **Every queue action is a Postgres function that locks the queue row**, so two
  phones joining at the same moment can't get the same place, a queue can't
  overfill, and a double tap on *Serve* does nothing.
- **Row level security on every table:** customers only see their own places in
  line, owners only their own queues. Nobody writes the waiting list directly.
- Positions come from ticket numbers; each queue keeps live counters that the
  screens subscribe to through Supabase Realtime.
- Notifications are written in the customer's language by the database, pushed
  by an Edge Function through FCM, and also delivered over Realtime while the app
  is open.
- A nightly job cleans up stale entries and old history. The free-tier project
  is kept awake by a pg_cron self-ping every 4 hours and a GitHub Actions ping
  every 6 hours.

## Tech

| | |
| --- | --- |
| App | Flutter, Bloc (cubits), flutter_map with CARTO tiles, Geolocator, flutter_local_notifications |
| Backend | Supabase: Auth, Postgres (RLS, PL/pgSQL), Realtime, Storage, Edge Functions (Deno), pg_cron, pg_net, Vault |
| Push | Firebase Cloud Messaging HTTP v1 |
| Website | HTML, CSS, JavaScript on Firebase Hosting |
| Type | Fraunces, Geist, IBM Plex Sans Arabic (all OFL) |
| Tests | 14 unit tests, 8 rendered screens (golden tests), 67 database checks with pgTAP on PGlite |

## Run it

```bash
flutter pub get
flutter run
```

The app talks to the live Supabase project out of the box (public defaults in
`lib/core/config.dart`). Push notifications need `android/app/google-services.json`
from the Firebase project, which is not committed.

Demo accounts (password `qnow-demo-2026`):

| Email | Role |
| --- | --- |
| `owner.pharmacie@qnow.test` | Business: Pharmacie El Amel, with a live waiting list |
| `owner.poste@qnow.test`, `owner.barber@qnow.test` | Businesses |
| `yacine@qnow.test`, `sara@qnow.test`, `amine@qnow.test` | Customers already in queues |

Setting up your own backend from scratch: **[docs/SUPABASE_SETUP.md](docs/SUPABASE_SETUP.md)**.

## Tests

```bash
flutter analyze
flutter test                                   # unit tests + screen renders (test/goldens)
npm install && npm run db:test                 # database: privileges, RLS, the whole queue and notification flow
```

## Project layout

```
lib/
  core/            theme, translations (en/fr/ar), shared widgets, validators
  data/            models and repositories (Supabase + Realtime)
  services/        push and local notifications, location
  features/        auth, customer, business, notifications, account, map picker
supabase/
  migrations/      the database (schema.sql = all migrations in one file)
  functions/       send-push Edge Function
  tests/           pgTAP tests
  seed.sql         demo data
website/           presentation site
test/              unit tests and screen renders
tools/             database test runner, publish script
```

## Team

QNow started as a mobile development project at **ENSIA** (Algiers) by a team of
four students in 2025–2026. The main contributor and the author of QNow 2.0 is
[Abderrahmane Hababela](https://abderahmaneh.github.io/my-portfolio/).
