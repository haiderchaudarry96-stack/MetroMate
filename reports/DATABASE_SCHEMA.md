# MetroMate database schema

PostgreSQL 17 stores accounts, timetables, transit geometry, journey selections and demo vehicle state. The migration and seed run from the backend project. The seed uses recognizable Faisalabad locations and illustrative fares, departures, and coordinates.

~~~mermaid
erDiagram
  ROLES ||--o{ USERS : assigns
  USERS ||--o{ SESSIONS : owns
  USERS ||--|| USER_PREFERENCES : configures
  USERS ||--o| DRIVERS : represents
  USERS ||--o{ NOTIFICATIONS : receives
  USERS ||--o{ SAVED_ROUTES : saves
  STOPS ||--o{ STOP_ALIASES : identifies
  STOPS ||--o{ ROUTE_STOPS : serves
  ROUTES ||--o{ ROUTE_STOPS : orders
  ROUTES ||--o| FARES : prices
  ROUTES ||--o{ SCHEDULES : schedules
  ROUTES ||--o{ TRIPS : assigns
  SCHEDULES o|--o{ TRIPS : references
  BUSES ||--o{ TRIPS : operates
  DRIVERS ||--o{ TRIPS : drives
  TRIPS ||--o{ BUS_POSITIONS : records
  ROUTES ||--o{ JOURNEY_LEGS : travels
  JOURNEYS ||--|{ JOURNEY_LEGS : contains
  JOURNEY_LEGS ||--|{ JOURNEY_LEG_STOPS : visits
  JOURNEYS ||--o{ SAVED_ROUTES : pins
~~~

Email and phone are individually unique. Passwords use bcrypt. Sessions have a UUID and an expiry and are deleted on logout. Route stops enforce unique stop and position per route. Schedule departures are unique within a route. A missing fare row means unknown fare. Money is integer paisa. Coordinates, state transitions, IDs, and referenced records have database constraints. Partial unique indexes limit active trips to one per driver and one per bus. User IDs scope saved routes and notifications.

A search materializes the returned itineraries into journey, leg, and ordered-stop records in a transaction. Each selection has a stable ID for its recorded fare, names, and timestamps. New fare, schedule, or active-status changes affect new searches. Historical selections and cached plans preserve the itinerary that was chosen.

The migration runner records each applied file transactionally. The demo seed preserves stable route IDs and adds the wider service windows to unedited baseline timetables. Custom timetables and existing trip references are preserved. SQLite caches retrieved itineraries by signed-in owner and exact journey ID on Android.

The Neon PostgreSQL 17 deployment applied both migrations and verified 20 tables, 26 foreign key constraints and zero unvalidated foreign keys in the application schema. The owner and restricted application login negotiated TLS 1.3. See the [cloud deployment report](CLOUD_DEPLOYMENT_REPORT.md) for the seed inventory and access checks.

The public demo has one designated passenger account. Its role is resolved from the database when a session is used. The API checks this role before administrative and driver operations. Saved journeys and notifications are scoped to the authenticated user ID.
