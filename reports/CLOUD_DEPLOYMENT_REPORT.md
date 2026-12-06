# MetroMate cloud deployment report

## Architecture

~~~mermaid
flowchart LR
    GitHub["MetroMate GitHub repository"] -->|Backend source| Vercel["Vercel Hobby Express function"]
    Android["Signed MetroMate Android APK"] -->|HTTPS and authenticated API requests| Vercel
    Vercel -->|Verified TLS through Neon connection pooler| Neon["Neon Free PostgreSQL 17"]
    Owner["Authorized database owner"] -->|Migrations and synthetic seed| Neon
    Android -->|Map tiles and road directions| OSM["OpenStreetMap services"]
~~~

The local deployment uses Docker Compose, PostgreSQL 17 and a Node.js 24 Express API. Local development uses the PostgreSQL `PG*` settings. The production API reads `DATABASE_URL`, `JWT_SECRET`, `SESSION_HOURS` and `APP_ENV`. Vercel terminates HTTPS and invokes the exported Express app on demand. Android uses SQLite for owner-scoped offline journey details and encrypted Android storage for session data.

The local emulator uses `http://10.0.2.2:8787/api`. The USB debug build uses `http://127.0.0.1:8787/api` with reverse forwarding. The cloud build requires its HTTPS API URL through `API_BASE_URL` and uses a separate Android package and release key. Both original APKs were copied outside OneDrive and their hashes matched the original files.

## Data and access

The PostgreSQL schema, relationships, constraints and indexes come from the project's [SQL migrations](../backend/migrations/). The existing seed supplies transit routes, stops, fares, daily schedules, accounts and simulated trips. The [database schema and ERD](DATABASE_SCHEMA.md) and [REST API documentation](API_DOCUMENTATION.md) describe these structures and operations.

The database owner handles schema and fixture provisioning. The API uses a restricted database login with certificate verification through the Neon pooler. Each function instance reuses one `pg.Pool` capped at three connections. Vercel's pool lifecycle hook releases idle connections before suspension. Express protects passenger, administrator and driver operations through expiring, database-backed JWT sessions and role checks. Public registration creates passenger accounts. The [public demo account](../README.md#public-passenger-demo) is a dedicated passenger. Administrator and driver passwords are provisioned separately. [Vercel database pooling](https://vercel.com/kb/guide/connection-pooling-with-functions)

Driver controls update simulated positions and trip state in PostgreSQL. The passenger tracking API reads those positions on demand. Saved routes, notifications, preferences and account sessions also persist in PostgreSQL.

## Deployment and verification status

| Check | Status |
| --- | --- |
| GitHub repository | [MetroMate source](https://github.com/haiderchaudarry96-stack/MetroMate) |
| Provider authorization | Neon Free organization and Vercel Hobby workspace verified. The workspace had no Pro trial. |
| Neon project | MetroMate created in Singapore on PostgreSQL 17 |
| Database schema, seed and runtime TLS | Both migrations applied. Verified 50 stops, 39 routes, 37 active routes, 956 schedules, 26 demo accounts, 50 demo trips, and zero invalid foreign keys. Owner and runtime connections negotiated TLS 1.3 with certificate verification. The runtime role could register users and had no schema creation or migration history update permission. |
| Backend preflight | 19 local HTTP and PostgreSQL integration tests passed. The Vercel entry handled 10 concurrent requests through at most three pooled connections to Neon. Sign-in, role restrictions and token revocation passed. |
| Flutter preflight | Analyzer clean and 10 tests passed, including cloud readiness and single submission. |
| Vercel HTTPS API | Production service returned 10 of 10 public HTTPS readiness requests without a platform login. [Production API health](https://metromate-faisalabad.vercel.app/api/health) |
| Production API test | Registration, authentication and role checks, route search and geometry, budget, travel assistant, saved routes, notifications, preferences, admin operations, and driver trip tracking passed on the deployed service. |
| Persistence | A saved itinerary was retrieved with the same ID and fare after a new production deployment and fresh login. The previous session token was rejected after logout. |
| Public passenger demo | The account could sign in and search for routes. Four administrator requests and two driver requests returned HTTP 403. A registration request that included an administrator role yielded a passenger account. Logout invalidated the session. |
| Signed cloud APK | `MetroMate.apk` was built in release mode and passed Android signature verification. It targets the production HTTPS endpoint and supports Android API 24 and above on arm64-v8a, armeabi-v7a and x86_64. Inspection found the compiled HTTPS URL and no signing secrets, database credentials or private demo passwords. |
| Signed Android app test | The signed APK installed on Android Emulator with zero ADB reverse mappings. Sign-in, a route from Batala Colony to Allied Hospital, its interactive map, a PKR 100 budget search, and a travel-assistant recommendation all used the production API. [Home](screenshots/android/cloud-home.png) · [Route results](screenshots/android/cloud-route-results.png) · [Journey map](screenshots/android/cloud-journey-map.png) · [Budget options](screenshots/android/cloud-budget-options.png) · [Travel assistant](screenshots/android/cloud-travel-assistant.png) |
| Physical Android test | The owner confirmed installation and successful functional testing on a physical Android phone. |
| GitHub v1.0.0 release | The [release](https://github.com/haiderchaudarry96-stack/MetroMate/releases/tag/v1.0.0) includes the existing signed [MetroMate.apk](https://github.com/haiderchaudarry96-stack/MetroMate/releases/download/v1.0.0/MetroMate.apk). |

The signed artifact has SHA-256 `e7649f132cc414b849935299d1b662870672aaeabd3b092d50b0921eae3bb4a9`.

## Publication security checks

Gitleaks scanned the Git history, and a separate audit checked tracked files, historical objects and annotated tags for private keys, environment files, provider tokens, credential-bearing URLs and known private deployment values. Both release APK archives passed the credential audit. The public passenger login is intentionally shared. Production database credentials, JWT secrets, privileged demo passwords and Android signing credentials are managed outside the repository.

## Free-tier limitations

Vercel Hobby is intended for personal and non-commercial projects. It caps included compute, invocations and network use. Function instances can restart or suspend and may need time to initialize on the next request. MetroMate stores shared data in Neon PostgreSQL. [Vercel Hobby plan](https://vercel.com/docs/plans/hobby)

Neon Free compute scales to zero after inactivity. The plan has limits on compute hours, storage and network transfer. Published bus times, fares and vehicle tracking use the synthetic course dataset. [Neon plans](https://neon.com/docs/introduction/plans)
