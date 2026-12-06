# MetroMate

MetroMate Phase 2 is a native Flutter Android app for planning journeys in a simulated Faisalabad transit network. The Express API handles authentication, routing, budgets, travel questions, and passenger and operator actions. PostgreSQL persists the data. Android uses SQLite for owner-scoped cached itineraries and secure storage for session tokens.

## Cloud deployment

The cloud APK uses an HTTPS API on Vercel and a PostgreSQL database on Neon. The [cloud deployment report](reports/CLOUD_DEPLOYMENT_REPORT.md) records the verified service, Android build, and release status. The USB and emulator debug builds below remain available for local development.

Deploy the `backend` directory to a Vercel **Hobby** project. The project configuration selects Express with Singapore as the preferred function region. Vercel runs the same Express app as a serverless function through `backend/src/app.js`. Set `APP_ENV=production`, set the pooled Neon runtime URL as `DATABASE_URL`, and configure `JWT_SECRET` in the project's protected Production environment. Use the stable production domain ending in `/api` for Android. `GET /api/health` verifies database readiness.

Run `npm run migrate` once with the Neon database owner connection before deploying. Use a restricted runtime database login on Render. Seed demo data and set separate demo passwords through the database owner connection before exposing the API. Cloud runtime startup does not seed accounts.

### Build the signed cloud APK

Set `METROMATE_KEYSTORE_PATH`, `METROMATE_KEYSTORE_PASSWORD`, `METROMATE_KEY_ALIAS` and `METROMATE_KEY_PASSWORD` in the local build process. The release variant uses the Android package `edu.nu.metromate.metromate.cloud` so it can be installed alongside the USB debug app. Keep the release keystore and Gradle cache outside OneDrive.

~~~powershell
pwsh -NoProfile -File mobile/build-android.ps1 -Action BuildCloud `
  -ApiBaseUrl "https://YOUR-VERCEL-PROJECT.vercel.app/api" `
  -GradleHome "D:/MetroMate-dev/gradle"
~~~

The build writes `mobile/artifacts/metromate-cloud.apk`. The first connection after an idle period can take longer while Vercel initializes the function and Neon starts its compute. The app checks API readiness before sending the requested action. [Vercel Hobby plan](https://vercel.com/docs/plans/hobby)

## Start PostgreSQL and the API

From the project root in PowerShell, use Node.js 24 LTS and Docker Compose. npm.cmd works in PowerShell without changing script execution policy.

~~~powershell
Set-Location backend
npm.cmd ci
npm.cmd run configure
Set-Location ..
docker compose --project-name metromate --env-file backend/.env up -d --wait db
Set-Location backend
npm.cmd run migrate
npm.cmd run seed
npm.cmd start
~~~

The configure command creates an untracked backend/.env with local credentials. It preserves an existing file. The demo seed requires a development environment and a DEMO_PASSWORD. The Express health check is available at [127.0.0.1:8787/api/health](http://127.0.0.1:8787/api/health). PostgreSQL uses host port 15432 by default and a named Docker volume. Configure a different PGPORT in backend/.env if necessary.

## Build and run Android

Flutter 3.50.2, Dart 3.14.2, Java 17, Android Platform 36, Build Tools 36.0.0 and NDK 28.2.13676358 were used for this project’s development tools. Use a fresh Windows terminal so it picks up the user PATH.

~~~powershell
flutter doctor -v
pwsh -NoProfile -File mobile/build-android.ps1 -Action Check
pwsh -NoProfile -File mobile/build-android.ps1 -Action Build
~~~

Run the script from the project root. It mirrors the sources into a local folder outside OneDrive, where Flutter and Gradle can create their long intermediate paths. It copies only the finished APK back to mobile/artifacts/metromate-debug.apk. On a machine with a separate Gradle cache drive, pass -GradleHome to reuse that cache.

Use the script with -Action Run -Device DEVICE_ID for the Android Emulator. The default development API URL is http://10.0.2.2:8787/api. The Android debug manifest allows HTTP for local development.

For a connected USB Android device, authorize USB debugging, then run these commands from the project root while the API is running.

~~~powershell
adb devices -l
adb reverse tcp:8787 tcp:8787
pwsh -NoProfile -File mobile/build-android.ps1 -Action Run -Device DEVICE_ID -ApiBaseUrl http://127.0.0.1:8787/api
~~~

To build a separate USB APK, use -Action Build -ApiBaseUrl http://127.0.0.1:8787/api -ApkName metromate-usb-debug.apk. The output is mobile/artifacts/metromate-usb-debug.apk. Keep the API running and use adb -d reverse tcp:8787 tcp:8787 when both an emulator and a USB phone are connected. Device integration tests use -Action DeviceTest -Device DEVICE_ID and read the demo password from the local backend configuration. For a debug APK on your local network, point -ApiBaseUrl at a reachable host and set the backend listen address.

## Demo accounts and flows

All three local demo accounts use the `DEMO_PASSWORD` value in your local `backend/.env`. The configure command generates that value for a fresh setup. Registration creates passenger accounts only.

| Role | Email |
| --- | --- |
| Passenger | passenger1@metromate.example.test |
| Driver | driver1@metromate.example.test |
| Administrator | admin@metromate.example.test |

1. **Find a route.** On the passenger dashboard, open Routes, choose FAST Campus and Clock Tower, then compare results. Open a result to see its stops and transfer guide. Save it, then reopen it from the dashboard.
   Tap **Use my location** in Routes or Budget Planner to choose from nearby stops. Android asks for location access when you use the button. MetroMate measures straight-line distance on the phone and uses the selected stop for the API request.
2. **Plan within a budget.** Choose the same endpoints in the budget form. Compare PKR 100 and PKR 200, then open an available fare breakdown. Time and service availability affect results.
3. **Ask the assistant.** From Explore, open Travel Assistant and ask “What is the cheapest route to Clock Tower from FAST Campus?” Use the recommendation to open the same itinerary.
4. **Try tracking.** Start your assigned trip as the driver and advance a position. Passenger Explore → Live Map shows the stored simulation while the trip is active.
5. **Manage routes.** Log in as the administrator, edit an unused route’s schedule or availability, and search again as a passenger to see the effect.

## Project references

- [v0.2.0 Android debug APK](https://github.com/haiderchaudarry96-stack/MetroMate/releases/tag/v0.2.0)
- [Phase 2 report](reports/PHASE_2_REPORT.md)
- [Flow map](reports/FLOW_MAP.md)
- [REST API](reports/API_DOCUMENTATION.md)
- [Database schema and ERD](reports/DATABASE_SCHEMA.md)
- [Test cases](reports/TEST_CASES.md)
- [Legacy Phase 1 reference](reports/PHASE_1_REPORT.md)

The HTML, CSS and JavaScript files at the root remain the Phase 1 visual reference. The Android app lives in mobile. Flutter implementation, database and test work in this handoff were performed with Codex. The supplied course handout did not identify individual group contributions.
