# MetroMate

## Project Overview

MetroMate is a Flutter Android app for planning bus journeys in Faisalabad. It helps riders compare travel times, fares, and transfers before choosing a route. Bus schedules, fares, and vehicle positions are synthetic demonstration data.

## Key Features

- Find routes by arrival time, fare, or number of transfers. Use your location to find a nearby boarding stop.
- Compare journeys against a budget and see fare breakdowns in PKR.
- Ask the travel assistant about routes, fares, and departures.
- View walking and bus legs, boarding points, and transfers on an interactive route map.
- Register or sign in, save journeys, reopen cached itineraries offline, and view in-app notifications.
- Manage the demo route network with an administrator account or simulate trip positions with a driver account.

## Technology Stack

| Layer | Technologies |
| --- | --- |
| Android | Flutter, Dart, SQLite, Android secure storage |
| Backend | Node.js 24, Express, HTTPS REST APIs |
| Database | PostgreSQL 17 on Neon Free |
| Hosting | Vercel Hobby |

## System Architecture

~~~mermaid
flowchart LR
    App["Flutter Android app"] -->|HTTPS REST and bearer token| API["Express API on Vercel"]
    API -->|Pooled TLS connection| DB["PostgreSQL on Neon"]
    App -->|Cached itineraries| Cache["On-device SQLite"]
~~~

The API authenticates users, calculates journeys and fares, and stores shared application data in PostgreSQL. [REST API reference](reports/API_DOCUMENTATION.md) · [Database schema and ERD](reports/DATABASE_SCHEMA.md)

## Application Screenshots

<img src="reports/screenshots/android/cloud-route-results.png" alt="Journey results with fares and transfer counts" width="210"> <img src="reports/screenshots/android/cloud-journey-map.png" alt="Journey map with bus legs and transfer stops" width="210"> <img src="reports/screenshots/android/cloud-budget-options.png" alt="Journey options within a travel budget" width="210">

## Download and Installation

1. Download the signed APK on a device running Android 7.0 or later. [Download MetroMate.apk](https://github.com/haiderchaudarry96-stack/MetroMate/releases/download/v1.0.0/MetroMate.apk)
2. Open the download and follow Android's installation prompts. If prompted, allow APK installation from the app that opened the file.
3. Open MetroMate with an internet connection. Create a passenger account or use the shared demo below.

| Public passenger demo | Value |
| --- | --- |
| Email | `public-demo@metromate.example.test` |
| Password | `MetroMate-Passenger-2026!` |

Use a personal account to keep your saved journeys and preferences separate from other demo users.

## Local Development Setup

**Prerequisites** Git, Node.js 24 with npm, Docker with Compose, Flutter with Dart 3.14.2 or a compatible version, JDK 17, Android SDK Platform 36, and an Android emulator.

~~~sh
git clone https://github.com/haiderchaudarry96-stack/MetroMate.git
cd MetroMate/backend
npm ci
npm run configure
cd ..
docker compose --project-name metromate --env-file backend/.env up -d --wait db
cd backend
npm run migrate
npm run seed
npm start
~~~

`npm run configure` generates an ignored `backend/.env` from [the template](backend/.env.example). Use `npm.cmd` if PowerShell blocks the npm script shim.

| Local settings | Example or default |
| --- | --- |
| `APP_ENV`, `HOST`, `PORT` | `development`, `127.0.0.1`, `8787` |
| `PGHOST`, `PGPORT`, `PGDATABASE`, `PGUSER` | `127.0.0.1`, `15432`, `metromate`, `metromate` |
| `PGPASSWORD`, `JWT_SECRET`, `DEMO_PASSWORD` | Separate generated values. For example, `<generated-local-value>`. |
| `SESSION_HOURS` | `72` |

In a second terminal, run the Android app from the repository root. The emulator uses `10.0.2.2` to reach the development API on the host.

~~~sh
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8787/api
~~~

[Android development guide](mobile/README.md)

## Deployment

The production Express API runs on **Vercel Hobby** at `https://metromate-faisalabad.vercel.app/api`. PostgreSQL runs on **Neon Free**. [Health check](https://metromate-faisalabad.vercel.app/api/health)

1. Apply migrations from `backend` using a Neon database owner connection.
2. Deploy `backend` as an Express project on Vercel. Set `APP_ENV=production`, the pooled runtime `DATABASE_URL`, and a generated `JWT_SECRET` in the production environment. Set `SESSION_HOURS` to override its 72-hour default.
3. Verify `GET /api/health` and use the production HTTPS base URL as Android's `API_BASE_URL`.

The first request after inactivity can take longer while the API and database start. [Deployment and verification report](reports/CLOUD_DEPLOYMENT_REPORT.md)

## Testing

The release verification passed 19 backend tests and 10 Flutter tests, with no Flutter analyzer issues. Production checks covered authentication, passenger and operator permissions, route planning, saved-journey persistence, and simulated tracking. The signed APK was tested on an Android emulator and a physical phone. [Test coverage and evidence](reports/TEST_CASES.md)

## Contributors

- **Haider Sultan** ([haiderchaudarry96-stack](https://github.com/haiderchaudarry96-stack)) maintains the repository and tested the signed Android release on a physical phone.
