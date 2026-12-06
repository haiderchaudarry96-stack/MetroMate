# MetroMate Development Phase 2

## Delivery and design

The primary application is a native Flutter Android project in mobile. The former web prototype remains available as a design reference. The app uses the supplied MetroMate colors, Raleway, Montserrat and Inter type, Figma SVG icons, and schematic map artwork. The Figma file was inspected without making edits. The Phase 1 exports include the 25 app frames, four overlays and reference state pages. A fresh Figma read also verified the source page inventory.

[Screen-by-screen flow map](FLOW_MAP.md) · [Phase 1 Figma evidence](PHASE_1_REPORT.md)

The Android version uses native Android status and navigation areas. Login adds a password and uses server-assigned roles. Stop selection uses a searchable stop list. Chat uses typed questions. The app uses calculated journey cards, live request timestamps and API fare values. Row lengths and scroll positions vary with returned data.

| 360 × 800 comparison | Observed difference |
| --- | --- |
| [Login](comparisons/android/login.png) | Registered email or phone and password replace the prototype's ID-only entry. The server chooses the role. |
| [Home](comparisons/android/home.png) | The account name, saved-route list and unread badge come from the current session. Longer stop names wrap into a second quick-destination row. |
| [Route Search](comparisons/android/route-search.png) | The endpoint fields open a searchable stop picker. The user can select a departure time and comparison preference. |
| [Route Results](comparisons/android/route-results.png) | The returned schedules, fares and route names determine the card content. Additional alternatives scroll, and Android Back returns to the form. |
| [Set Budget](comparisons/android/set-budget.png) | Stop and decimal budget inputs are editable. Search computes the outcome when submitted. |
| [Travel Assistant](comparisons/android/travel-assistant.png) | The user can type a question with an origin or pick a starting stop. The response reflects the query and database. The capture includes the previous save confirmation. |

## Windows environment

| Component | Verification |
| --- | --- |
| Flutter and Dart | Flutter stable 3.50.2 and Dart 3.14.2 |
| Java | Eclipse Temurin JDK 17.0.21.1+2 |
| Android | API 36 and 35, Build Tools 36.0.0, Platform Tools 37.0.3, NDK 28.2.13676358 and CMake 3.22.1. Android 14 x86-64 AVD booted with WHPX. |
| Node.js and npm | Node 24.19.0 LTS (Krypton), npm 11.17.0 |
| Git | Git for Windows 2.55.0 |
| PostgreSQL | PostgreSQL 17.12 in the MetroMate Docker Compose service |
| Gradle | Project wrapper 9.5.0 using Java 17 |

Flutter and Java are installed for the current Windows user. The SDK is reached through the no-space junction D:\MetroMate-dev\android-sdk. User PATH contains Flutter, Java and Android command-line tools. JAVA_HOME, FLUTTER_HOME, ANDROID_HOME and ANDROID_SDK_ROOT are configured. Android licenses were accepted with authorization. Flutter Doctor recognized the Android build toolchain. Its Visual Studio warning concerns Windows desktop builds.

## Architecture and data

The Flutter user interface calls an Express REST API. The API authorizes requests with expiring JWTs, validates the corresponding PostgreSQL session, uses bcrypt for password hashes, and revokes the session on logout. Driver and administrator authorization comes from server roles. Local Android secure storage persists a session across restarts. SharedPreferences stores onboarding and local preference information. SQLite persists retrieved itinerary payloads under an owner ID for offline access.

| Demo entity | Verified record count |
| --- | ---: |
| Stops | 50 |
| Routes | 39, including 37 active |
| Buses | 20 |
| Daily schedule entries | 956 across the 39 catalogued routes |
| Passenger accounts | 15 |
| Driver accounts | 10 |
| Administrator accounts | 1 |
| Notifications | 20 |
| Driver trip assignments | 50 |

The seeded network connects all 50 stops in both directions and includes direct and transfer alternatives, inactive routes and unknown fares. The test suite creates a separate unserved stop to verify empty results and administrative changes. A Compose restart preserved all 13 itinerary records created during verification, and the live API health check recovered afterward.

[Database schema and ERD](DATABASE_SCHEMA.md) · [REST API and examples](API_DOCUMENTATION.md)

## Core tasks and supporting functionality

| Feature | Implemented behavior |
| --- | --- |
| Find a route | Searches the active timetable graph for the two selected stops. Returns direct and transfer alternatives. The selected journey ID identifies fare, dates, stops and details in downstream screens. |
| Plan a budget | Uses the same routing service. Integer paisa determine eligibility, leg fares, remaining budget and the minimum known fare. Unknown fares are never treated as confirmed within budget. |
| Travel assistant | Matches requested intent and database aliases, uses the same journey or budget query, and generates a reply from the selected plan. Missing and ambiguous endpoints and unsupported questions receive guidance. |
| Saved routes | User-specific saved itinerary IDs remain in PostgreSQL and are protected against duplicate saves. The app offers Undo after saving or removing an entry. |
| Notifications and settings | Reads and updates the signed-in inbox, read/unread state, preference and notification badge. Native confirmation protects cache clearing and logout. |
| Offline routes | Opens previously retrieved, owner-scoped SQLite details and labels the retrieval timestamp. Operations that require an online service remain unavailable on the cached view. |
| Administration | Searches and maintains route details, direction, ordered stops, daily departures, fare, availability, and eligible route removal. Referential integrity protects historical routes from deletion. |
| Driver and tracking | The driver starts and ends an assigned trip, advances a stored synthetic position, and views that trip on the schematic map. Tracking follows active trip state. |

The search explores noncyclic paths of up to four transit legs in the 24 hours after the requested departure. It uses active services, ordered stop offsets, and daily schedules. It allows 3–45 minutes per transfer, checks later departures when a connection is missed, and keeps alternatives with useful price, arrival-time, or transfer tradeoffs. Fastest prioritizes earliest arrival. Cheapest prioritizes known total fare. Fewer transfers prioritizes leg count. Results show the departure date, arrival date when different, and the separate waits before boarding and between buses. A historical itinerary keeps the original selected fare and timestamps when an administrator changes future service.

Routes and Budget Planner offer **Use my location**. The app requests foreground location on demand, measures straight-line distance to the nearest mapped stops, and uses the stop selected by the rider. The route API receives that stop ID. [Flutter Geolocator](https://pub.dev/packages/geolocator)

**Show on map** displays the selected journey on an interactive street map. A GPS start adds a dashed walking leg, and its duration shifts the earliest available bus departure. Each bus leg has its own color, with markers for boarding, transfer stops and arrival. The app estimates bus road paths from ordered stops and keeps the demo timetable for arrival and fare calculations. It shows approximate stop-to-stop lines when the road service is unavailable. [OpenStreetMap routing](https://routing.openstreetmap.de/about.html)

For the 21:00 FAST Campus to Clock Tower demo, the updated PKR 120 journey arrives at 22:10. It includes 62 minutes riding and 8 minutes between buses. The PKR 180 express arrives at 21:35 with no transfer. Both results were verified against the live local API and seeded PostgreSQL timetable. The Android UI displayed the corresponding elapsed times and transfer wait. [Updated route results](screenshots/android/updated-route-results.png)

The coordinated timetable was extended to the rest of the Faisalabad demo network. For a 17:50 departure from D Ground to Faisalabad Airport, the scheduled arrival is 19:10 with 76 minutes riding, a four-minute transfer, and a PKR 140 fare. The network tests also cover Airport Shuttle, Industrial Express, Samanabad Loop, and West Residential journeys. Existing admin-edited timetable entries are preserved when the demo seed is reapplied.

University Link Return serves Agriculture University Library and UAF Main Gate toward Clock Tower. Its departures connect with City Green Return and Campus Return for FAST Campus journeys. The example itinerary from the library has two transfers and a PKR 148 demo fare.

The East–West, South–Civic, North District and Farm District links run in both directions, with staggered transfers through Clock Tower. They connect stops that had no boarding or return service, including Batala Colony, Sahianwala and Canal Outpost.

## States and validation

Required input, amount format, identical stops, duplicate account and invalid credential checks operate in the frontend or API as appropriate. The app distinguishes real pending requests, unavailable connections, an empty route result, an unknown fare, budget exceptions, expired sessions, and successful changes. Relevant loading controls disable repeat submission. When GPS is unavailable or permission is declined, passengers can select their starting stop manually. The fleet map continues to use stored simulated vehicle positions.

## Verification

| Check | Result |
| --- | --- |
| PostgreSQL migration and repeatable seed | Passed. Record counts above were verified directly. |
| Backend HTTP unit and integration tests | 19 passed, 0 failed, including end-to-end timing and fare checks for all 37 active services |
| Stop-to-stop coverage | All 2,450 ordered pairs of distinct stops returned a scheduled journey in audits at 08:00, 14:00 and 21:30 PKT. Android displayed and mapped the new Batala Colony to Allied Hospital direct service. |
| Data mutation tests | Passed: added route and notification, fare and schedule changes, deactivation, and deletion constraints |
| PostgreSQL restart persistence | Passed. The database contained 13 journey rows before and after restart. |
| Flutter dependencies | pub get succeeded |
| Flutter analysis | No issues in the verified source tree |
| Host Flutter unit and widget tests | 9 passed, 0 failed, including GPS origin ranking, the walking-time adjustment and the fallback when street routing is unavailable. Verification used a source mirror outside OneDrive. |
| Debug APK | Both APK variants were rebuilt. The signed USB APK was installed and launched on the physical Android phone. The phone reached the backend over USB and received HTTP 200. |
| Native Android UI | Verified onboarding and real login, route search and exact details, the PKR 200 budget flow and PKR 20 remaining after the PKR 180 fare, and the assistant handoff to a PKR 120 transfer journey. |
| Native automated integration test | 1 passed, 0 failed on the Android 14 emulator. Tested live API login, exact route details, restored secure session, SQLite cache and owner isolation, saved routes, budget, assistant and logout. |
| GPS origin picker | The updated APK returned FAST Campus as the closest stop to the injected emulator GPS fix. Selecting the result populated the starting point. [Emulator capture](screenshots/android/use-my-location.png) |
| Journey map | The updated APK drew a 672 m walking path from an injected GPS position to D Ground, both bus legs, the Clock Tower transfer, and the airport destination. The USB APK installed and launched on the physical phone, and its USB connection returned HTTP 200. [Emulator capture](screenshots/android/journey-map.png) |

[Test coverage and isolation](TEST_CASES.md)

[Android screenshots](screenshots/android/) · [Debug APK release](https://github.com/haiderchaudarry96-stack/MetroMate/releases/tag/v0.2.0)

## OneDrive build path

OneDrive rejected a generated Flutter Secure Storage synthetic class path under mobile/build. The generated build tree was moved outside the synced Desktop folder. The Windows build script stages source and runs Flutter in local AppData. Only the finished APK is copied back. Flutter analysis, host tests, emulator integration, and a fresh debug build passed through the script. The signed APK was reinstalled and launched on the emulator. The OneDrive copy of mobile/build remained absent.


## Run and demo access

The root README has the PowerShell commands to configure, start and seed the database and backend, then build and connect an emulator or USB device. The fictional login emails are passenger1@metromate.example.test, driver1@metromate.example.test, and admin@metromate.example.test. They use the `DEMO_PASSWORD` value in the ignored local `backend/.env`, which also stores the generated API and database secrets.

[Installation, run and demo steps](../README.md)

## Course Phase 4 Section 7

| Item | Coverage |
| --- | --- |
| 7.1 Working application | Native screens, dynamic PostgreSQL content, navigation, validation and feedback for three core tasks |
| 7.2 Stack | Flutter and Dart on Android, Express and PostgreSQL, local fixture insertion through the seed, SQLite on Android |
| 7.3 Feature status | Core and supporting features are described above. The verification table records the executed checks. |
| 7.4 Figma vs app | Six side-by-side native comparisons and a difference table are included. |
| 7.5 Repository and demo | Local setup and sample credentials are documented. A hosted demo, group video and student contribution attribution await the group’s submission work. |
| 7.6 Backend bonus | Persistent PostgreSQL with real login, registration, password hashing, server-side validation, role permissions, parameterized queries, migrations and an API reference |

## Limitations and Phase 3

Timetables and prices are synthetic. Driver position changes are explicit simulator actions. Voice recognition, live fleet GPS, traffic-aware travel times, and push notification delivery are outside this phase. The app uses snapshot-based cache refresh on demand and has no background synchronization. The route search is bounded to four legs and daily recurring service. The debug configuration uses local HTTP. Driver and administrator operations were verified over HTTP. A full manual audit of operator screens and assistive technology remains open. Phase 3 should address release signing, HTTPS deployment, the course demo video and submission packaging.
