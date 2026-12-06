# MetroMate cloud deployment report

## Architecture

~~~mermaid
flowchart LR
    GitHub["Private GitHub repository"] -->|Build from backend directory| Render["Render Free Node.js service"]
    Android["Signed MetroMate Android APK"] -->|HTTPS and authenticated API requests| Render
    Render -->|Verified PostgreSQL TLS and restricted runtime role| Neon["Neon Free PostgreSQL 17"]
    Owner["Authorized database owner"] -->|Migrations and synthetic seed| Neon
    Android -->|Map tiles and road directions| OSM["OpenStreetMap services"]
~~~

The local deployment uses Docker Compose, PostgreSQL 17 and a Node.js 24 Express API. Local development uses the PostgreSQL `PG*` settings. The production API reads `DATABASE_URL`, `JWT_SECRET`, `SESSION_HOURS`, `APP_ENV` and Render's `PORT`. Production HTTPS terminates at Render. Android uses SQLite for owner-scoped offline journey details and encrypted Android storage for session data.

The local emulator uses `http://10.0.2.2:8787/api`. The USB debug build uses `http://127.0.0.1:8787/api` with reverse forwarding. The cloud build requires its HTTPS API URL through `API_BASE_URL` and uses a separate Android package and release key. Both original APKs were copied outside OneDrive and their hashes matched the original files.

## Data and access

The PostgreSQL schema, relationships, constraints and indexes come from the project's [SQL migrations](../backend/migrations/). The existing seed supplies transit routes, stops, fares, daily schedules, accounts and simulated trips. The [database schema and ERD](DATABASE_SCHEMA.md) and [REST API documentation](API_DOCUMENTATION.md) describe these structures and operations.

The database owner handles schema and fixture provisioning. The API uses a restricted database login with certificate verification. Express protects passenger, administrator and driver operations through expiring, database-backed JWT sessions and role checks. Public registration creates passenger accounts. Passenger, driver and administrator demo passwords are provisioned separately and distributed through authorized channels.

## Deployment and verification status

| Check | Status |
| --- | --- |
| GitHub repository | [Private MetroMate source](https://github.com/haiderchaudarry96-stack/MetroMate) |
| Provider authorization | Neon Free organization and Render workspace access verified |
| Neon project | MetroMate created in Singapore on PostgreSQL 17 |
| Database schema, seed and runtime TLS | Verification in progress |
| Render HTTPS API | Deployment pending |
| Signed cloud APK and Android API test | Pending a healthy HTTPS backend |
| Independent physical mobile-data test | Pending |
| GitHub v1.0.0 release | Pending independent Android verification |

## Free-tier limitations

Render Free services spin down after 15 minutes of inactivity and generally take about a minute to restart. Included instance hours, bandwidth and pipeline limits apply. Files on the service instance are ephemeral. MetroMate stores shared data in Neon PostgreSQL. [Render Free services](https://render.com/docs/free)

Neon Free compute scales to zero after inactivity. The plan has limits on compute hours, storage and network transfer. Published bus times, fares and vehicle tracking use the synthetic course dataset. [Neon plans](https://neon.com/docs/introduction/plans)
