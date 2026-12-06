# MetroMate automated test coverage

## Backend HTTP and isolation

The Node test suite creates a uniquely named PostgreSQL test database, applies migrations, seeds it twice, runs the Express app on an ephemeral port, then drops the test database. Production and development records are outside the suite. Expected travel times, transfer points, fare totals, budget differences and route mutation values are asserted independently.

- Authentication and authorization cover valid login, invalid password, two accounts, duplicate account, malformed sign-up, bcrypt storage, expired and invalid JWTs, forbidden privileged access, and revoked sessions.
- Routing covers multiple endpoints, direct and transfer paths, alternatives, unknown fare, disconnected stops, disabled routes, preference comparators, consistent selected details and malformed endpoints.
- Budget covers blank, zero, negative, nonnumeric, decimal, maximum, exact fare, below fare, high budget, unknown fare exclusion, and changed routes.
- Assistant covers aliases and capitalization, different origin and destination pairs, cheapest and fastest preferences, schedule, fare, affordability, missing and ambiguous destinations, unsupported questions, and no journey.
- Shared behavior covers saving an exact route, duplicate prevention, account ownership, Undo, durable inbox read states and preferences, driver ownership and tracking, API outage response, and recovery.
- Mutation tests create a valid new route, change its PostgreSQL fare and departure, verify recalculated results, deactivate it, insert a notification, test route-delete eligibility, and verify that deactivation affects passenger search.

## Flutter

Host tests verify currency rules and timezone formatting, HTTP payload mapping, expired-session callback behavior, and client form validation. The Android integration test exercises live API login, loading an exact journey, cached itinerary access and owner isolation, saved-route persistence across session reconstruction, budget and assistant calls, Undo and logout. See the Phase 2 report for executed, skipped and failed checks.

## Cloud release verification

| Check | Observed result |
| --- | --- |
| Automated suites | 19 backend tests and 10 Flutter tests passed. Flutter analysis reported no issues. |
| Public HTTPS API | 10 of 10 readiness requests succeeded. Registration, login, logout, and application API requests reached the Neon-backed Express service. |
| Public demo authorization | The demo signed in and searched routes. Four administrator and two driver requests returned HTTP 403. Public registration assigned the passenger role even when the request included an administrator role. |
| Routing and passenger flows | Route search, geometry, budget, travel assistant, saved journeys, notifications and preferences passed on the deployed API. |
| Authorized operator flows | Administrator operations and driver trip start, simulated tracking and trip end passed with their assigned roles. |
| Persistence and errors | A saved itinerary retained its ID and fare after a redeployment. Logout revoked the token. An unknown endpoint returned HTTP 401 before login and HTTP 404 with a valid session. |
| Signed Android APK | The Android emulator used zero ADB reverse mappings. Login, route search, route map, budget search and assistant recommendation used the production API. The owner also confirmed successful testing on a physical Android phone. |

See the [cloud deployment report](CLOUD_DEPLOYMENT_REPORT.md) for the signed APK checksum and Android screenshots.
