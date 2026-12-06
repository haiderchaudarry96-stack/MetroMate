import assert from 'node:assert/strict';
import { randomBytes, randomInt } from 'node:crypto';

const { api, passengerPassword, integrationPassword, driverPassword, adminPassword } =
  JSON.parse(process.env.METROMATE_SMOKE_CONFIG ?? '{}');
const base = new URL(api);
assert.equal(base.protocol, 'https:');
assert.equal(base.pathname, '/api');
assert.ok(!base.username && !base.password && !base.search && !base.hash);

async function request(path, { method = 'GET', body, token, status = 200 } = {}) {
  const response = await fetch(base.href + path, {
    method, redirect: 'error', signal: AbortSignal.timeout(25_000),
    headers: {
      Accept: 'application/json',
      ...(body && { 'Content-Type': 'application/json' }),
      ...(token && { Authorization: 'Bearer ' + token }),
    },
    body: body && JSON.stringify(body),
  });
  assert.ok([status].flat().includes(response.status), method + ' ' + path + ' HTTP ' + response.status);
  return response.status === 204 ? null : response.json();
}

const tokens = [];
async function login(identifier, password, role) {
  const { user, token } = await request('/auth/login', {
    method: 'POST', body: { identifier, password },
  });
  assert.equal(user.role, role);
  tokens.push(token);
  return token;
}
const demo = (name, password, role) => login(name + '@metromate.example.test', password, role);
const run = (path, token, options = {}) => request(path, { ...options, token });
const fixedSearch = { originId: 1, destinationId: 2, departAt: '2030-01-01T16:00:00Z' };
const marker = randomBytes(5).toString('hex').toUpperCase();
let admin;
let driver;
let pendingRoute;
let activeTrip;

try {
  assert.equal((await request('/health')).status, 'ready');
  await request('/me', { status: 401 });
  const loginTest = {
    name: 'Cloud QA Passenger',
    email: 'qa-' + marker.toLowerCase() + '@metromate.example.test',
    phone: '039' + String(randomInt(100_000_000)).padStart(8, '0'),
    password: randomBytes(20).toString('hex'),
    role: 'admin',
  };
  await request('/auth/register', { method: 'POST', body: { ...loginTest, phone: '1' }, status: 400 });
  const registered = await request('/auth/register', { method: 'POST', body: loginTest, status: 201 });
  tokens.push(registered.token);
  assert.equal(registered.user.role, 'passenger');
  await request('/auth/register', { method: 'POST', body: loginTest, status: 409 });
  const registeredToken = await login(loginTest.email, loginTest.password, 'passenger');
  assert.equal((await run('/me', registeredToken)).id, registered.user.id);
  await run('/admin/routes', registeredToken, { status: 403 });
  await run('/admin/routes', registeredToken, { method: 'POST', body: {}, status: 403 });
  await run('/driver/trips', registeredToken, { status: 403 });
  console.log('PASS registration, login, validation and role isolation');

  const passenger = await demo('passenger1', passengerPassword, 'passenger');
  const integration = await demo('passenger2', integrationPassword, 'passenger');
  assert.equal((await run('/stops', passenger)).stops.length, 50);
  assert.equal((await run('/routes', passenger)).routes.length, 37);
  const { journeys } = await run('/journeys/search', passenger, { method: 'POST', body: fixedSearch });
  const plan = journeys.find(journey => journey.totalFarePaisa === 12_000);
  assert.ok(plan);
  const detail = await run('/journeys/' + plan.id, passenger);
  assert.equal(detail.destinationId, 2);
  assert.equal(detail.legs[0].stops[0].id, 1);
  assert.ok(detail.legs.every(leg => leg.stops.every(stop => Number.isFinite(stop.latitude))));
  const budget = await run('/journeys/budget', passenger, {
    method: 'POST', body: { ...fixedSearch, budget: '120.00' },
  });
  assert.ok(budget.affordable.some(item => item.totalFarePaisa === 12_000 && item.remainingPaisa === 0));
  await run('/journeys/budget', passenger, {
    method: 'POST', body: { ...fixedSearch, budget: 'invalid' }, status: 400,
  });
  const assistant = await run('/assistant', passenger, {
    method: 'POST', body: { question: 'Cheapest bus from FAST Campus to Clock Tower', departAt: fixedSearch.departAt },
  });
  assert.equal(assistant.journey.destinationId, 2);
  console.log('PASS routes, geometry, budget, travel assistant and input errors');

  await run('/saved/' + plan.id, integration, { method: 'PUT', status: [200, 201] });
  assert.ok((await run('/saved', integration)).saved.some(item => item.id === plan.id));
  assert.ok(!(await run('/saved', registeredToken)).saved.some(item => item.id === plan.id));
  await run('/saved/' + plan.id, registeredToken, { method: 'PUT', status: 201 });
  await run('/saved/' + plan.id, registeredToken, { method: 'DELETE', status: 204 });
  assert.deepEqual((await run('/saved', registeredToken)).saved, []);
  const notices = (await run('/notifications', integration)).notifications;
  assert.ok(notices.length);
  await run('/notifications/' + notices[0].id, registeredToken, { method: 'PATCH', status: 404 });
  await run('/notifications/' + notices[0].id, integration, { method: 'PATCH', status: 204 });
  await run('/notifications/read-all', integration, { method: 'POST', status: 204 });
  assert.equal((await run('/notifications', integration)).unread, 0);
  const prefs = await run('/preferences', registeredToken);
  assert.equal(prefs.routePreference, 'fastest');
  const updated = await run('/preferences', registeredToken, {
    method: 'PATCH', body: { routePreference: 'cheapest', notifications: false },
  });
  assert.equal(updated.routePreference, 'cheapest');
  assert.equal(updated.notifications, false);
  console.log('PASS saved routes, notifications and account isolation');

  admin = await demo('admin', adminPassword, 'admin');
  const testRoute = {
    code: 'QA-' + marker, name: 'Cloud QA route', active: false, farePaisa: 4500,
    stops: [{ stopId: 1, offsetMinutes: 0 }, { stopId: 2, offsetMinutes: 44 }],
    departures: [600],
  };
  pendingRoute = (await run('/admin/routes', admin, { method: 'POST', body: testRoute, status: 201 })).id;
  await run('/admin/routes/' + pendingRoute, admin, { method: 'PUT', body: { ...testRoute, farePaisa: 4600 } });
  assert.ok((await run('/admin/routes', admin)).routes.some(row => row.id === pendingRoute && row.farePaisa === 4600));
  await run('/admin/routes/' + pendingRoute, admin, { method: 'DELETE', status: 204 });
  pendingRoute = undefined;
  console.log('PASS administrator create, update, read and delete');

  driver = await demo('driver1', driverPassword, 'driver');
  await run('/admin/routes', driver, { status: 403 });
  const localDay = new Intl.DateTimeFormat('en-CA', { timeZone:'Asia/Karachi', dateStyle:'short' }).format(new Date());
  const { trips } = await run('/driver/trips', driver);
  const today = trips.filter(item => item.status === 'assigned' && item.serviceDate === localDay);
  const trip = today.find(item => item.routeCode === 'MM-01') ?? today[0];
  assert.ok(trip, 'An assigned demo driver trip is required for today');
  const driverPath = '/driver/trips/' + trip.id;
  assert.equal((await run(driverPath + '/start', driver, { method: 'POST' })).status, 'active');
  activeTrip = driverPath;
  await run(driverPath + '/position', driver, { method: 'POST' });
  const tracking = await run('/tracking?tripId=' + trip.id, passenger);
  assert.equal(tracking.simulated, true);
  assert.equal(tracking.buses[0].tripId, trip.id);
  const journeyTracking = await run('/tracking?journeyId=' + plan.id, passenger);
  assert.equal(journeyTracking.buses.some(bus => bus.tripId === trip.id),
    plan.legs.some(leg => leg.routeId === trip.routeId));
  assert.equal((await run(driverPath + '/end', driver, { method: 'POST' })).status, 'ended');
  activeTrip = undefined;
  assert.deepEqual((await run('/tracking?tripId=' + trip.id, passenger)).buses, []);
  console.log('PASS driver assignment, trip state, position and tracking');

  await run('/auth/logout', registeredToken, { method: 'POST', status: 204 });
  tokens.splice(tokens.indexOf(registeredToken), 1);
  await run('/me', registeredToken, { status: 401 });
  await request('/debug', { status: 401 });
  await run('/debug', passenger, { status: 404 });
  console.log('PASS session revocation and unknown endpoint handling');
  console.log('Saved journey for restart verification: ' + plan.id);
} finally {
  if (activeTrip) await run(activeTrip + '/end', driver, { method: 'POST' }).catch(() => {});
  if (pendingRoute) await run('/admin/routes/' + pendingRoute, admin, { method: 'DELETE', status: 204 }).catch(() => {});
  await Promise.allSettled(tokens.map(token => run('/auth/logout', token, { method: 'POST', status: 204 })));
}
