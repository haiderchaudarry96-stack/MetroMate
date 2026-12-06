# MetroMate cloud deployment

## Production services

| Component | Configuration |
| --- | --- |
| Backend | Node.js 24 and Express on Vercel Hobby |
| Database | PostgreSQL 17 on Neon Free in Singapore |
| API base URL | `https://metromate-faisalabad.vercel.app/api` |
| Readiness check | [GET /api/health](https://metromate-faisalabad.vercel.app/api/health) |
| Android release | [v1.0.0](https://github.com/haiderchaudarry96-stack/MetroMate/releases/tag/v1.0.0) · [MetroMate.apk](https://github.com/haiderchaudarry96-stack/MetroMate/releases/download/v1.0.0/MetroMate.apk) |

The signed APK supports Android 7.0 and newer on arm64-v8a, armeabi-v7a, and x86_64. APK SHA-256 `e7649f132cc414b849935299d1b662870672aaeabd3b092d50b0921eae3bb4a9`.

## Deployment configuration

1. Create a PostgreSQL 17 database on Neon. Run `npm ci` and `npm run migrate` from `backend` with `DATABASE_URL` set to the direct database owner connection. For a new demonstration database, seed it once with the owner connection, `APP_ENV=development`, and a generated `DEMO_PASSWORD`. Keep privileged fixture accounts separate from the shared passenger login.
2. Deploy `backend` as a Vercel Express project. [Project configuration](../backend/vercel.json) sets the install command and preferred function region. [Express on Vercel](https://vercel.com/docs/frameworks/backend/express)
3. Set the following values in the protected production environment. Use a database role with only the data and sequence privileges required by the API. Reserve schema changes and seeding for the owner role. [Neon connection pooling](https://neon.com/docs/connect/connection-pooling)

| Variable | Value |
| --- | --- |
| `APP_ENV` | `production` |
| `DATABASE_URL` | Pooled Neon connection URL for the restricted runtime role |
| `JWT_SECRET` | Random secret of at least 32 characters |
| `SESSION_HOURS` | Session lifetime from 1 to 168 hours, default 72 |

4. Deploy and verify that `GET /api/health` returns HTTP 200 and `status: ready`. Configure Android with the stable HTTPS API base as `API_BASE_URL`. [Android build and signing guide](../mobile/README.md#release-builds)

## Data and access

The Express function uses a certificate-verified TLS connection to the Neon pooler and reuses a pool of up to three connections per instance. PostgreSQL stores transit fixtures, sessions, saved journeys, notifications, preferences, and simulated vehicle positions. Android uses SQLite for cached itineraries and secure storage for session tokens.

Express validates input and enforces passenger, administrator, and driver roles. Public registration assigns the passenger role. The shared demo account has passenger permissions. [REST API reference](API_DOCUMENTATION.md) · [Database schema and ERD](DATABASE_SCHEMA.md)

## Verification

| Check | Result |
| --- | --- |
| Database | Two migrations applied. Verified 50 stops, 39 routes including 37 active routes, 956 schedules, 26 provisioned fixture accounts, and 50 fixture trips. Foreign-key integrity passed. Owner and runtime connections negotiated TLS 1.3. |
| Automated tests | 19 backend tests and 10 Flutter tests passed. Flutter analysis reported no issues. |
| Production API | Readiness, registration, login, route search and geometry, budget, assistant, saved routes, notifications, preferences, and authorized operator actions passed. A saved itinerary retained its ID and fare after a redeployment. Logout revoked the session. |
| Demo permissions | The demo signed in and searched routes. Four administrator requests and two driver requests returned HTTP 403. |
| Android release | Android signature verification passed. The signed APK used the production API on an emulator with zero ADB reverse mappings. The project maintainer confirmed physical Android installation and functional testing. |
| Release security | The repository and Git history passed secret scans. Both release APKs passed an archive credential scan. Production secrets and signing keys are held outside the repository. |

[Test coverage](TEST_CASES.md) · [Android screenshots](screenshots/android/)

## Limitations

Bus schedules, fares, and vehicle tracking are synthetic. The first request after inactivity can take longer while the Vercel function and Neon compute start. Both plans have usage limits. [Vercel Hobby plan](https://vercel.com/docs/plans/hobby) · [Neon plans](https://neon.com/docs/introduction/plans)
