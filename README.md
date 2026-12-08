# QNow

**Skip the line, keep your place.** Virtual queues for businesses and their
customers, in English, French and Arabic, synced live on Supabase.

Website and Android download: <https://qnow-77ce4.web.app>

A business opens queues for its counters, sees the waiting list update live and
serves people one by one, adding walk-ins by hand. Customers find queues nearby
on a map, join from their phone, watch their place move and get a notification
when their turn is near.

| Joined queues | Available queues | Business: waiting list |
| --- | --- | --- |
| ![Joined queues](test/goldens/customer_joined.png) | ![Map of nearby queues](test/goldens/customer_available.png) | ![Waiting list](test/goldens/business_queue.png) |

| Welcome | Your queues | Arabic, right to left |
| --- | --- | --- |
| ![Welcome](test/goldens/welcome.png) | ![Your queues](test/goldens/business_home.png) | ![Arabic](test/goldens/customer_joined_ar.png) |

## Features

**Customers**
- Map of nearby queues with live counts, search by name or city, distance and estimated wait
- Join up to three queues; big ticket number, people ahead, progress, estimated wait
- "Almost your turn" and "It's your turn!" alerts (push when closed, in-app when open), mutable per queue
- Directions and call buttons, notification inbox

**Businesses**
- Several queues per business, each with capacity and a default pace
- Live waiting list: **Call** the first person, **Serve**, get the **Next** one ready, mark no-shows, remove
- Walk-ins added by hand, pause / close (releases everyone with a notification) / delete
- Live numbers: waiting now, real average wait today, measured pace, served today
- Business profile with category and a map location picker

**Everyone**
- Email sign-up, password reset by email link that opens the app, change password, delete account
- English, French and Arabic (right to left), switchable at any time

## How it is built

| Layer | |
| --- | --- |
| App | Flutter, Bloc (cubits), flutter_map (CARTO light tiles), Geolocator |
| Backend | Supabase: Auth, Postgres with row level security, Realtime, Edge Functions, pg_cron |
| Push | Firebase Cloud Messaging (HTTP v1) from the `send-push` Edge Function |
| Fonts | Fraunces, Geist, Geist Mono, IBM Plex Sans Arabic (all OFL, bundled) |

All queue changes go through Postgres functions that lock the queue row, so
tickets, capacity and "one place per person" hold even when many phones act at
once. Positions come from ticket numbers; live counters on each queue drive the
realtime screens. See [docs/SUPABASE_SETUP.md](docs/SUPABASE_SETUP.md).

```
lib/
  main.dart, app.dart          start-up, providers, auth gate
  core/                        config, theme (colors, type), l10n (en/fr/ar), widgets, utils
  data/models, repositories    Supabase access, realtime streams
  services/                    push + local notifications, location
  features/
    auth/                      welcome, login, sign-up, password reset
    customer/                  map + list, ticket cards
    business/                  your queues, waiting list, queue form, business setup
    notifications/             inbox
    account/                   profile, language, help, legal pages
    location/                  map picker
website/                       presentation site (Firebase Hosting)
supabase/
  migrations/                  the database (schema.sql = all of them in one file)
  functions/send-push/         FCM sender
  tests/                       pgTAP tests (run on PGlite, no Docker)
  seed.sql                     demo data
test/                          unit tests + screen renders (docs/screenshots)
```

## Run it

```bash
flutter pub get
flutter run
```

That's all: the app talks to the live Supabase project (defaults in
`lib/core/config.dart`), and push notifications use `android/app/google-services.json`
(git-ignored; download it from the `qnow-77ce4` Firebase project on a new machine).
Demo accounts and how the backend is set up: [docs/SUPABASE_SETUP.md](docs/SUPABASE_SETUP.md).

To use another Supabase project: `cp env/qnow.env.example env/qnow.env`, fill it in,
and run `flutter run --dart-define-from-file=env/qnow.env`.

Publish a new version (release APKs to the website): `bash tools/publish.sh`.

## Tests

```bash
flutter analyze
flutter test test/unit_test.dart                         # validators, translations, models, errors
flutter test test/screens_test.dart --update-goldens     # re-render the screenshots in test/goldens
npm install && npm run db:test                           # 67 database checks (PGlite + pgTAP)
```

## Team

Started as an ENSIA project by a team of four (2025–2026). Rebuilt as QNow 2.0.
