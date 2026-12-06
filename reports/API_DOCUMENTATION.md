# MetroMate REST API

The local development API listens on 127.0.0.1:8787. Android Emulator reaches it through 10.0.2.2. A USB device can use adb reverse with an APK built using the device loopback URL. All responses use JSON except 204 responses. Errors have an error object with code and message. Timetables use daily synthetic departures in Faisalabad. All amounts returned by the API use integer paisa.

The cloud Android build uses `https://metromate-faisalabad.vercel.app/api`. The public health check returns readiness JSON. Passenger, admin, and driver data require a MetroMate bearer token. The shared demo account listed in the README can use passenger endpoints. The deployed API returned HTTP 403 when that account attempted administrative reads, writes, and deletes, or driver trip operations. [Production API health](https://metromate-faisalabad.vercel.app/api/health) · [Public passenger demo](../README.md#install-on-android) · [Cloud deployment report](CLOUD_DEPLOYMENT_REPORT.md)

| Method and path under /api | Access | Input and result |
| --- | --- | --- |
| GET /health | Public | Checks PostgreSQL connectivity |
| POST /auth/register | Public, rate limited | name, email, phone and password. Creates a passenger account and issues a token. |
| POST /auth/login | Public, rate limited | identifier and password. Returns token and user including server-assigned role. |
| POST /auth/logout | Signed in | Revokes the current token’s database session |
| GET /me | Signed in | Current user |
| GET /stops | Signed in | Stop IDs, names and coordinates |
| GET /routes | Signed in | Active route list |
| POST /journeys/search | Signed in | originId, destinationId, optional preference and departAt. Returns journeys in preference order. |
| POST /journeys/budget | Signed in | Search input plus a decimal PKR budget string. Returns affordable, alternatives, minimumPaisa and budgetPaisa. |
| GET /journeys/:id | Signed in | An itinerary snapshot with ordered legs, fares, stop times and stop coordinates |
| POST /assistant | Signed in | question, optional originId and departAt. Returns a recommendation, clarification, or empty result. |
| GET /saved | Signed in | Current account’s saved itinerary IDs and endpoint names |
| PUT /saved/:id | Signed in | Saves an exact itinerary. Retries do not duplicate records. |
| DELETE /saved/:id | Signed in | Removes an exact itinerary from the user’s saved list |
| GET /notifications | Signed in | Current account’s notices and unread count |
| PATCH /notifications/:id | Signed in | Marks an owned notification as read |
| POST /notifications/read-all | Signed in | Marks all owned notifications as read |
| GET/PATCH /preferences | Signed in | Reads or updates notifications and routePreference |
| GET /admin/routes | Admin | Route list including fare, ordered stops, and daily departure minutes |
| POST /admin/routes | Admin | code, name, active, farePaisa or null, stops with stopId and offsetMinutes, and departures as minute-of-day integers |
| PUT /admin/routes/:id | Admin | Replaces editable details atomically. An active driver trip prevents editing its route. |
| DELETE /admin/routes/:id | Admin | Eligible records only. Route history prevents removal. |
| GET /driver/trips | Driver | Current and upcoming assignments scoped to the signed-in driver |
| POST /driver/trips/:id/start | Driver | Starts the selected, assigned trip on its service day |
| POST /driver/trips/:id/position | Driver | Stores the next simulated position along the assigned route |
| POST /driver/trips/:id/end | Driver | Ends an active trip and removes it from active tracking |
| GET /tracking | Signed in | Active positions, optionally filtered by journeyId or tripId |

Search preferences are fastest, cheapest, and transfers. Use an ISO 8601 timestamp with an offset for departAt. Budget accepts PKR 0.01 through PKR 1,000,000 with up to two decimals. Missing fares are null and cannot qualify as within budget.

The planner uses scheduled departures and keeps transfer connections of 3–45 minutes. It checks later departures if the first service misses the connection, collapses equivalent line sequences, and retains alternatives with a meaningful fare, arrival-time, or transfer tradeoff. Search and budget results report durationMinutes, rideMinutes, transferWaitMinutes, and waitBeforeDepartureMinutes. Journey details report the same boarding-to-arrival metrics. The pre-boarding wait depends on the search request.

Each leg's ordered stops include `latitude` and `longitude` alongside the stop ID, name and scheduled time. The Android app uses these coordinates to request road paths for the selected journey. When a rider starts from GPS, Android sends MetroMate the selected stop ID and the expected time at that stop. OpenStreetMap's routing service receives the coordinates needed for walking directions.

## PowerShell examples

Run from the project root after configuring and seeding the local database.

~~~powershell
$api = 'http://127.0.0.1:8787/api'
$demoPassword = node --env-file=backend/.env -p 'process.env.DEMO_PASSWORD'
$login = Invoke-RestMethod "$api/auth/login" -Method Post -ContentType 'application/json' -Body (@{
  identifier = 'passenger1@metromate.example.test'
  password = $demoPassword
} | ConvertTo-Json)
$headers = @{ Authorization = "Bearer $($login.token)" }
$search = @{ originId = 1; destinationId = 2; preference = 'cheapest' }
$routes = Invoke-RestMethod "$api/journeys/search" -Method Post -Headers $headers -ContentType 'application/json' -Body ($search | ConvertTo-Json)
$search.budget = '200.00'
Invoke-RestMethod "$api/journeys/budget" -Method Post -Headers $headers -ContentType 'application/json' -Body ($search | ConvertTo-Json)
if ($routes.journeys.Count -gt 0) {
  Invoke-RestMethod "$api/journeys/$($routes.journeys[0].id)" -Headers $headers
}
~~~
