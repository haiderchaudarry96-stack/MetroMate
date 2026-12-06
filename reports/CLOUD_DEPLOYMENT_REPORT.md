# MetroMate cloud deployment report

## Architecture

~~~mermaid
flowchart LR
    GitHub["Private GitHub repository"] -->|Deploy backend source| Vercel["Vercel Hobby Express function"]
    Android["Signed MetroMate Android APK"] -->|HTTPS and authenticated API requests| Vercel
    Vercel -->|Verified TLS through Neon connection pooler| Neon["Neon Free PostgreSQL 17"]
    Owner["Authorized database owner"] -->|Migrations and synthetic seed| Neon
    Android -->|Map tiles and road directions| OSM["OpenStreetMap services"]
~~~

The local deployment uses Docker Compose, PostgreSQL 17 and a Node.js 24 Express API. Local development uses the PostgreSQL `PG*` settings. The production API reads `DATABASE_URL`, `JWT_SECRET`, `SESSION_HOURS` and `APP_ENV`. Vercel terminates HTTPS and invokes the exported Express app on demand. Android uses SQLite for owner-scoped offline journey details and encrypted Android storage for session data.

The local emulator uses `http://10.0.2.2:8787/api`. The USB debug build uses `http://127.0.0.1:8787/api` with reverse forwarding. The cloud build requires its HTTPS API URL through `API_BASE_URL` and uses a separate Android package and release key. Both original APKs were copied outside OneDrive and their hashes matched the original files.

## Data and access

The PostgreSQL schema, relationships, constraints and indexes come from the project's [SQL migrations](../backend/migrations/). The existing seed supplies transit routes, stops, fares, daily schedules, accounts and simulated trips. The [database schema and ERD](DATABASE_SCHEMA.md) and [REST API documentation](API_DOCUMENTATION.md) describe these structures and operations.

The database owner handles schema and fixture provisioning. The API uses a restricted database login with certificate verification through the Neon pooler. Each function instance reuses one `pg.Pool` capped at three connections. Vercel's pool lifecycle hook releases idle connections before suspension. Express protects passenger, administrator and driver operations through expiring, database-backed JWT sessions and role checks. Public registration creates passenger accounts. Passenger, driver and administrator demo passwords are provisioned separately and distributed through authorized channels. [Vercel database pooling](https://vercel.com/kb/guide/connection-pooling-with-functions)

Driver controls update simulated positions and trip state in PostgreSQL. The passenger tracking API reads those positions on demand. Saved routes, notifications, preferences and account sessions also persist in PostgreSQL.

## Deployment and verification status

| Check | Status |
| --- | --- |
| GitHub repository | [Private MetroMate source](https://github.com/haiderchaudarry96-stack/MetroMate) |
| Provider authorization | Neon Free organization verified. Vercel Hobby authorization in progress. |
| Neon project | MetroMate created in Singapore on PostgreSQL 17 |
| Database schema, seed and runtime TLS | Both migrations applied. Verified 50 stops, 39 routes, 37 active routes, 956 schedules, 26 demo accounts, 50 demo trips, and zero invalid foreign keys. Owner and runtime connections negotiated TLS 1.3 with certificate verification. The runtime role could register users and had no schema creation or migration history update permission. |
| Backend preflight | 19 local HTTP and PostgreSQL integration tests passed. A loopback instance using the production configuration and Neon passed sign-in, separate demo passwords, passenger role restrictions, validation and revocation before public deployment. |
| Flutter preflight | Analyzer clean and 10 tests passed, including cloud readiness and single submission. |
| Vercel HTTPS API | Deployment pending Vercel authorization. |
| Signed cloud APK and Android API test | Pending a healthy HTTPS backend |
| Independent physical mobile-data test | Pending |
| GitHub v1.0.0 release | Pending independent Android verification |

## Free-tier limitations

Vercel Hobby is intended for personal and non-commercial projects. It caps included compute, invocations and network use. Function instances can restart or suspend and may need time to initialize on the next request. MetroMate stores shared data in Neon PostgreSQL. [Vercel Hobby plan](https://vercel.com/docs/plans/hobby)

Neon Free compute scales to zero after inactivity. The plan has limits on compute hours, storage and network transfer. Published bus times, fares and vehicle tracking use the synthetic course dataset. [Neon plans](https://neon.com/docs/introduction/plans)
