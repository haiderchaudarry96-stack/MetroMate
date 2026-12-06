import { bottomNav, button, escapeHTML, feedback, field, icon, map, optionCard, routeCard, shell, statusBar } from './components.js';

const primary = (label, to, className) => button(label, { to, className });
const secondary = (label, to, className) => button(label, { to, style: 'secondary', className });
const textLink = (label, to, className) => button(label, { to, style: 'text', className });
const submit = (label, className) => button(label, { submit: true, className });
const eyebrow = label => '<p class="eyebrow">' + label + '</p>';
const title = label => '<h1 id="screen-title" tabindex="-1">' + label + '</h1>';
const badge = label => '<span class="badge">' + label + '</span>';

const feedbackStates = {
  'login-error': ['Check your details', 'Enter the ID or phone number registered with your institution.', 'Try Again', 'login'],
  'budget-error': ['Enter a valid budget', 'Enter an amount greater than zero in PKR.', 'Edit Budget', 'budget'],
  'route-loading': ['Finding your routes…', 'Checking sample routes and estimated fares.', 'Cancel', 'search', true],
  'assistant-loading': ['Finding an answer…', 'MetroMate is checking available travel information.', 'Cancel', 'assistant', true],
  'signup-success': ['Account created', 'Your sample account is ready. Continue to MetroMate.', 'Continue', 'home'],
  'notifications-empty': ["You're all caught up", 'New travel updates will appear here.', 'Back to home', 'home'],
  'offline-empty': ['No saved routes', 'Connect to the internet and save a route to use later.', 'Back to home', 'home'],
  'map-offline': ['Map unavailable', 'Connect to the internet to view updated bus information.', 'Retry', 'map'],
  'trip-ended': ['Trip completed', 'Your sample bus trip has ended successfully.', 'Back to dashboard', 'driver'],
  'settings-saved': ['Preferences saved', 'Your selected preferences have been updated.', 'Done', 'settings'],
  'permission': ['Location access is off', 'Allow location access to see nearby stops, or enter a destination manually.', 'Open settings', 'settings'],
  'server-error': ['Something went wrong', "We couldn't load your travel information. Please try again.", 'Try Again', 'search'],
  'session-expired': ['Please sign in again', 'Your session has expired. Sign in to continue using MetroMate.', 'Login', 'login'],
  'admin-empty': ['No routes available', 'Add a route to begin managing bus services.', 'Add Route', 'admin']
};

function splash() {
  return statusBar() + '<main class="content splash"><a href="#onboarding" aria-label="Start MetroMate" class="splash-link"><div class="brand">' +
    '<div class="brand-icon">' + icon('transport') + '</div>' + title('MetroMate') +
    '</div><span class="progress" aria-hidden="true"></span></a></main>';
}

function onboarding() {
  return shell('<div class="onboarding-preview">' + map('onboarding') + title('Just ask where you want to go') +
    '<p class="dots" aria-hidden="true"><span></span><span></span><span></span></p></div><div class="actions onboarding-actions">' +
    secondary('Skip', 'login', 'green') + primary('Next', 'login') + '</div>', { nav: null, theme: 'onboarding' });
}

function login(data, state) {
  const roles = [['student', 'Student/<br>Staff'], ['driver', 'Driver'], ['admin', 'Admin']];
  return shell('<div class="login-panel"><span class="locale-badge">EN</span>' + title('Log in') +
    '<p class="muted inset">Choose your role to get started.</p><form id="login-form">' +
    '<fieldset class="roles"><legend>I am a</legend><div class="role-grid">' +
    roles.map(([key, label]) => '<label><input type="radio" name="role" value="' + key + '"' +
      (state.role === key ? ' checked' : '') + '><span>' + label + '</span></label>').join('') +
    '</div></fieldset>' +
    field('ID or phone', 'identifier', { value: state.identifier, placeholder: 'Enter ID or phone number' }) +
    '<p class="muted hint">Use the details registered with your institution.</p>' + submit('Continue', 'login-continue') +
    '</form>' + button('New user? Create an account&nbsp; →', { to: 'signup', style: 'muted', className: 'registration' }) +
    '</div><div class="login-support"><p>Having trouble logging in?</p>' +
    button('Contact support', { action: 'support', style: 'text' }) + '</div>', { nav: null, theme: 'login' });
}

function signup() {
  return shell(eyebrow('WELCOME TO METROMATE') + '<h2 class="headline">Create your account</h2>' +
    '<p class="muted">Save your routes and plan your daily travel with confidence.</p><div class="panel panel-green">' +
    badge('Student / Staff') + '<small>University members can find shuttle and city-bus connections in one place.</small></div>' +
    '<form id="signup-form" class="stack" novalidate><div class="card round stack compact">' +
    field('Your full name', 'full-name', { placeholder: 'Muneeb Ahmed', autocomplete: 'name' }) +
    field('University ID', 'university-id', { placeholder: '24F-0777' }) +
    field('Mobile number', 'mobile', { placeholder: '03XX XXX XXXX', inputmode: 'tel', autocomplete: 'tel' }) +
    '<p class="form-error" hidden role="alert"></p></div>' + submit('Create account') + '</form>' +
    textLink('Already registered?&nbsp; Log in', 'login', 'left'), { title: 'Sign Up', back: 'login', nav: 'search', theme: 'signup stack' });
}

function home(data) {
  return shell('<div class="home-top"><div class="home-row"><p class="greeting">GOOD MORNING</p>' +
    button('Explore&nbsp; ›', { to: 'explore', style: 'soft', className: 'explore-entry' }) + '</div>' +
    '<div class="home-row"><h1 id="screen-title" tabindex="-1">' + data.passenger + '</h1>' +
    '<a class="icon-button" href="#notifications" aria-label="Notifications">' + icon('bell') + '</a></div>' +
    '<div class="search-entry"><a href="#search">' + icon('search') + '<span>Where do you want to go?</span></a>' +
    '<a class="icon-button" href="#assistant" aria-label="Travel Assistant">' + icon('mic') + '</a></div>' +
    '<h2 class="quick-title">Quick destinations</h2><div class="three">' +
    ['Campus', 'Home', 'Library'].map(label => '<a class="button button-secondary quick" href="#search" data-destination="' + label + '">' + label + '</a>').join('') +
    '</div><div class="home-row recent-header"><h2>Recent routes</h2>' + textLink('View all', 'results') + '</div></div>' +
    '<div class="recent-routes">' + data.recent.map(([name, description, meta]) =>
      '<a href="#detail" class="recent-route"><strong>' + name + '</strong><span>' + description + '</span><small>' + meta + '</small></a>'
    ).join('') + '</div>' +
    button('Plan a budget-friendly route&nbsp; →', { to: 'budget', style: 'soft', className: 'left home-budget' }),
    { nav: 'home', theme: 'home' });
}

function search(data, state) {
  return shell('<div class="search-intro">' + eyebrow('PLAN A TRIP / 01') + '<h2 class="headline">Find your best route</h2></div>' +
    '<form id="search-form" class="search-form"><div class="trip-box">' +
    field('Starting point', 'origin', { value: state.origin }) +
    field('Destination point', 'destination', { value: state.destination }) +
    '<div class="budget-label"><strong>Travel budget</strong>' + badge('Optional') + '</div>' +
    button('PKR&nbsp;&nbsp; 200&nbsp;&nbsp;&nbsp;&nbsp; ⌄', { to: 'budget', style: 'soft', className: 'left search-budget' }) + '</div>' +
    '<fieldset class="preferences"><legend>Your preference?</legend><div>' +
    ['Lowest fare', 'Fewer transfers'].map(label => '<label><input type="checkbox" name="preference" value="' + label + '"' +
      (state.preferences.includes(label) ? ' checked' : '') + '><span class="badge">' + label + '</span></label>').join('') +
    '</div></fieldset><p class="form-error" hidden role="alert"></p>' +
    '<div class="search-actions">' + submit('Find routes') + textLink('Try empty results (demo)', 'empty-results') +
    textLink('Destination not found? Try demo', 'not-found') + '</div></form>',
    { title: 'Route Results', headerStyle: 'circle', theme: 'search' });
}

function results(data) {
  return shell(eyebrow('JOURNEY OPTIONS / 02') + '<h2 class="headline">Routes to Clock Tower</h2>' +
    '<p class="muted small">FAST-NUCES → Clock Tower</p><div class="badge-row">' +
    badge('3 sample routes') + badge('Estimated fares') + '</div><div class="stack">' +
    data.results.map(routeCard).join('') + '</div><p class="footnote">Sample fare data · Record date: 10 Nov 2026 (demo only). Operator fares are unverified.</p>',
    { title: 'Route Results', back: 'search', headerStyle: 'circle', theme: 'results' });
}

function details(data, state) {
  return shell('<div class="detail-row"><strong>BUS 24 · OUTBOUND</strong><button class="icon-button" data-action="save" ' +
    'type="button" aria-label="Save route" aria-pressed="' + state.saved + '">' + icon('star') + '</button></div>' +
    '<h2 class="headline">FAST Main Gate to Campus Interchange</h2><p class="muted">6 stops · 15 min</p>' +
    '<h3 class="green">Stops &amp; times</h3><ol class="stop-list">' +
    data.stops.map(([stop, time]) => '<li class="card">' + icon('stop-dot') +
      '<span>' + stop + '</span><time>' + time + '</time></li>').join('') + '</ol>' +
    primary('Track this bus', 'map'), { title: 'Route Details', back: 'home', headerStyle: 'circle', theme: 'detail' });
}

function transfer() {
  const leg = (n, name, description, fare) => '<article class="card transfer-leg"><span class="tile">' + n +
    '</span><div><strong>' + name + '</strong><small>' + description + '</small><span class="text-action">Estimated fare Rs ' + fare + '</span></div></article>';
  return shell(eyebrow('TRANSFER GUIDE / CAMPUS + CITY') + '<h2 class="headline">Change buses, not plans</h2>' +
    '<p class="small muted">A clear connection between your university shuttle and the city bus.</p>' +
    '<div class="panel panel-green"><div class="badge-row">' + badge('2 transport legs') + badge('1 transfer') +
    '</div><strong>FAST-NUCES → Clock Tower</strong></div>' +
    leg(1, 'University Shuttle', 'Board at Main Gate · alight at Campus Interchange', 50) +
    '<div class="walk-strip"><b>05</b> 5 min walk to the connecting stop</div>' +
    leg(2, 'Green Bus Connection', 'Board at Central bus stop · alight at Clock Tower', 70) +
    '<div class="total-strip"><b>Example total</b><strong>Rs 120</strong></div>' +
    primary('View journey details', 'journey'), { title: 'Route Details', back: 'results', headerStyle: 'circle', theme: 'transfer stack' });
}

function journey(data, fares = false) {
  const legs = data.journey.map(([name, first, start, last, end, note, fare], i) =>
    '<li class="card journey-leg"><strong>' + (i + 1) + '&nbsp; ' + name + '</strong><span class="muted">' + first +
    '&nbsp; ' + start + '<br>' + last + '&nbsp; ' + end + '</span><small class="green">' + note +
    (fares ? ' · PKR ' + fare : '') + '</small></li>').join('');
  return shell('<div class="panel panel-green trip-summary"><h2>45 min</h2>' +
    (fares ? '<small class="muted">FAST Main Gate → Clock Tower</small>' : '') + '<p class="muted">09:45 – 10:30</p>' +
    (fares ? '<small class="muted">Estimated total fare: PKR 120</small>' : '') +
    '<small class="green">2 buses · 1 walk · 1 transfer' +
    (fares ? '<br>PKR 80 left from your budget' : '') + '</small></div><h3>' +
    (fares ? 'Your Route' : 'Your route') + '</h3><ol class="stack journey-legs">' + legs + '</ol>' +
    (fares ? '' : '<strong>Arrive at Clock Tower</strong>') +
    primary(fares ? 'Find routes' : 'View journey details', 'map'),
    { title: fares ? 'Fare Breakdown' : 'Green Metro transfer', back: fares ? 'affordable' : 'transfer',
      headerStyle: fares ? 'plain' : 'circle', theme: 'journey stack' });
}

function budget(data, state) {
  return shell('<form id="budget-form" class="stack budget-form">' +
    field('From', 'budget-origin', { value: state.budgetOrigin }) + field('To', 'budget-destination', { value: state.budgetDestination }) +
    field('Maximum travel budget', 'budget-amount', { value: state.amount, inputmode: 'decimal' }) +
    '<p class="muted">Budget for your complete journey.</p><p class="form-error" hidden role="alert"></p>' + submit('Find routes') +
    '</form>' + textLink('Try PKR 50 budget (demo)&nbsp; ›', 'budget-help', 'low-budget-demo'),
    { title: 'Set Budget', back: 'home', headerStyle: 'circle', theme: 'budget' });
}

function affordable(data, state) {
  const sampleLabel = Number(state.amount.trim().replace(/^PKR\s*/i, '')) === 200 ? 'Budget' : 'Sample budget';
  return shell('<strong>FAST Main Gate → Clock Tower</strong>' + secondary(sampleLabel + ': PKR 200 · Edit budget', 'budget', 'green') +
    data.budgetOptions.map((option, i) => optionCard(option, i === 2)).join('') +
    '<p class="footnote">All fares are sample estimates.</p>',
    { title: 'Route Options', back: 'budget', theme: 'affordable stack' });
}

function notFound(data) {
  const stop = (name, distance) => '<a class="card option-card" href="#search" data-destination="' + name +
    '"><strong>' + name + '</strong><span class="amber">' + distance + '</span><span class="text-action">Choose nearby stop</span></a>';
  return shell('<div class="not-found-intro"><h2>We couldn’t find that place</h2>' +
    '<strong>Check the spelling or choose a nearby stop</strong><h3>Nearby stops</h3></div>' +
    stop('University Main Gate', '300 m away · 3 min walk') + stop('Motorway Interchange', '7 min walk') +
    optionCard([...data.budgetOptions[1].slice(0, 5), 'View details', 'results']),
    { title: 'Route Options', back: 'search', theme: 'not-found stack' });
}

function budgetHelp() {
  return shell(eyebrow('BUDGET CHECK / ACTION NEEDED') + '<div class="panel panel-warn">' + badge('No affordable route') +
    '<h2>Your Rs 50 limit is too low for the known routes.</h2><small>We found a route, but its estimated fare is higher than your budget.</small></div>' +
    '<strong>Here is the difference</strong><div class="actions"><div class="panel panel-green"><small>Your budget</small><strong>Rs 50</strong></div>' +
    '<div class="panel panel-warn"><small>Minimum known</small><strong>Rs 60</strong></div></div>' +
    '<div class="card"><strong>You are short by Rs 10</strong><small>Increase your budget or choose another destination to try again.</small></div>' +
    '<div class="panel panel-warn"><strong>Another route has an unknown fare</strong><small>MetroMate cannot label it within budget until every paid leg has a verified estimate.</small></div>' +
    primary('Change budget', 'budget') + secondary('Edit destination', 'search') +
    '<p class="footnote">All amounts are illustrative test data.</p>',
    { title: 'Budget Help', back: 'budget', time: '9:41', theme: 'budget-help stack' });
}

function assistant(data, state) {
  return shell('<div class="conversation"><p class="conversation-date">Today</p><p class="chat-meta user-meta">You · 9:41</p>' +
    '<p class="chat-message">' + escapeHTML(state.message) + '</p><p class="chat-meta">Travel assistant · 9:41</p>' +
    '<article class="assistant-answer"><h2>Shuttle + Green Bus</h2><p class="muted">1 transfer to Clock Tower · 45 min</p>' +
    (/clock tower/i.test(state.message) ? '' : '<p class="footnote">Sample answer for Clock Tower.</p>') +
    '<dl><dt>Board at</dt><dd>Main Gate</dd><dt>Get off at</dt><dd>Clock Tower</dd><dt>Departure time</dt><dd>9:45 AM</dd></dl>' +
    primary('View route details', 'transfer') + '</article></div>' +
    '<form id="assistant-form" class="chat-form"><label class="sr-only" for="message">Type a message</label><input id="message" name="message" autocomplete="off" maxlength="100" placeholder="Type a message">' +
    '<button class="icon-button chat-voice" type="button" data-action="voice" aria-label="Voice input demo">' + icon('voice') +
    '</button><button class="icon-button chat-send" type="submit" aria-label="Send message">↑</button></form>',
    { title: 'Travel Assistant', back: 'explore', time: '9:41', theme: 'assistant' });
}

function settings(data, state) {
  const row = (label, meta, action, to) => {
    const inner = '<span>' + label + '</span><small>' + meta + '</small>';
    return to ? '<a class="card setting-row" href="#' + to + '">' + inner + '</a>' :
      '<button type="button" class="card setting-row" data-action="' + action + '">' + inner + '</button>';
  };
  return shell('<div class="panel panel-green profile"><h2>' + data.passenger +
    '</h2><p>muneeb.ahmed@example.com · Demo</p>' + button('Edit profile', { action: 'profile', style: 'text', className: 'left' }) +
    '</div><p class="group-label">PREFERENCES</p>' + row('Language', 'English ›', 'language') +
    row('Notifications', 'On ●', '', 'notifications') + '<p class="group-label">SUPPORT &amp; STORAGE</p>' +
    row('Clear cache', (state.cleared ? '0 MB' : '24 MB') + ' ›', 'clear') + row('Help', '›', 'support') +
    button('Log out', { action: 'logout', style: 'secondary', className: 'green' }) +
    '<p class="footnote centered">Version 1.0.0</p>',
    { title: 'Settings', headerStyle: 'simple', time: null, nav: 'settings', theme: 'settings stack' });
}

function notifications(data) {
  return shell(secondary('Mark all as read', 'notifications-empty', 'green') + '<h2 class="section-title">Today</h2>' +
    data.notifications.map(([name, a, b, status], i) => '<article class="card"><strong>' + name +
      '</strong><p class="muted">' + a + '<br>' + b + '</p><small class="' + (i === 2 ? 'red' : 'green') +
      '">' + status + '</small></article>').join('') + '<p class="footnote centered">You’re all caught up</p>',
    { title: 'Notifications', headerStyle: 'simple', time: null, nav: 'notifications', theme: 'notifications stack' });
}

function offline(data, state) {
  const routes = state.cleared ? [] : data.offline;
  return shell('<h2>You’re offline</h2><p class="muted">Check your connection. You can still use your saved routes.</p>' +
    '<h3>Saved routes · ' + (routes.length + Number(state.saved)) + ' routes</h3><p class="small muted">Available on this device</p>' +
    (state.saved ? '<a href="#detail" class="card compact-card"><strong>FAST Main Gate to Campus Interchange</strong><small class="green">Bus 24 · 15 min</small></a>' : '') +
    routes.map(([name, trip, meta]) => '<article class="card"><strong>' + name + '</strong><p class="muted">' + trip +
      '</p><small class="green">' + meta + '</small></article>').join('') + primary('Retry', 'home'),
    { title: 'Offline Routes', back: 'explore', time: null, theme: 'offline stack' });
}

function explore() {
  const rows = [
    ['⌂', 'Home', 'Your transport dashboard', 'home'], ['↗', 'Routes', 'Search and compare journeys', 'search'],
    ['₨', 'Budget', 'Affordable travel planning', 'budget'], ['✧', 'Travel Assistant', 'Ask about your bus journey', 'assistant'],
    ['◎', 'Live Map', 'Bus location demonstration', 'map'], ['↓', 'Offline Routes', 'View saved travel information', 'offline'],
    ['!', 'Notifications', 'Arrival and delay updates', 'notifications'], ['⚙', 'Settings', 'Language, profile and help', 'settings']
  ];
  return shell('<div class="explore-list">' + rows.map(([glyph, name, description, to]) =>
    '<a class="card explore-item" href="#' + to + '"><span class="tile" aria-hidden="true">' + glyph +
    '</span><div><strong>' + name + '</strong><small>' + description + '</small></div><b aria-hidden="true">›</b></a>').join('') + '</div>',
    { title: 'Explore', time: null, nav: 'explore', theme: 'explore' });
}

function liveMap() {
  return shell(map('live') + '<div class="panel panel-green trip-summary"><h2>Arrives in 6 min</h2>' +
    '<p class="muted">Bus 24 · Downtown<br>Central Station</p><small class="green">Last updated 10:24 AM</small></div>',
    { title: 'Live Bus Map', back: 'explore', time: '10:24', theme: 'live stack' });
}

function admin(data) {
  return shell('<h2 class="section-title">Bus routes</h2><p class="muted">Manage route details and availability.</p>' +
    '<small class="green">6 routes · All active</small><div class="stack compact">' +
    data.admin.map(([name, meta], i) => '<article class="card compact-card"><strong>Route 0' + (i + 1) +
      ' · Active</strong><small>' + name + '</small><small class="green">' + meta +
      ' · <button class="inline-button" data-action="admin-edit" type="button">Edit / Deactivate</button></small></article>').join('') + '</div>' +
    button('+ Add Route', { action: 'admin-add', className: 'admin-add' }),
    { title: 'Route Management', back: 'login', time: null, nav: null, theme: 'admin stack',
      right: button('Exit', { to: 'login', style: 'soft', className: 'exit' }) });
}

function driver(data, active) {
  return '<main class="content driver" aria-labelledby="screen-title"><div class="driver-label">9:41 &nbsp;&nbsp;&nbsp; METROMATE · DRIVER DEMO</div>' +
    title(active ? 'Trip in progress' : 'Driver Dashboard') +
    '<p class="small muted">' + (active ? 'Your sample bus trip is running.' : 'View your assigned campus shuttle trip.') + '</p>' +
    '<div class="panel panel-green"><small class="green">BUS 24 · CAMPUS SHUTTLE</small><strong>Main Gate → Campus Interchange</strong>' +
    '<small class="green">Trip status: ' + (active ? 'ACTIVE (demo)' : 'Ready to start') + '</small></div>' +
    eyebrow('UPCOMING STOPS') + '<ol class="stack">' +
    data.driver.map(([name, time], i) => '<li><strong>' + (i + 1) + '&nbsp; ' + name + '</strong><small>' + time + '</small></li>').join('') + '</ol>' +
    '<small class="driver-note">Static route preview · no real GPS or driver updates.</small><div class="driver-actions stack">' +
    (active ? primary('End Trip (demo)', 'trip-ended') + secondary('View Bus Map (demo)', 'map', 'green') :
      primary('Start Trip', 'driver-active') + secondary('Back to Login', 'login', 'green')) + '</div></main>';
}

function emptyResults() {
  return '<main class="content empty-results" aria-labelledby="screen-title"><div class="feedback-brand">MetroMate</div><section>' +
    title('No routes found') + '<p class="muted">Try another destination or change your travel preferences.</p></section>' +
    button('Edit search', { to: 'search', style: 'soft', className: 'left' }) + '</main>' + bottomNav('search');
}

const screens = {
  splash, onboarding, login, signup, home, search, results, detail: details, transfer,
  journey: data => journey(data), budget, affordable, fare: data => journey(data, true),
  'not-found': notFound, 'budget-help': budgetHelp, assistant, settings, notifications, offline, explore,
  map: liveMap, admin, driver: data => driver(data, false), 'driver-active': data => driver(data, true), 'empty-results': emptyResults
};

export function isScreen(key) {
  return Object.hasOwn(screens, key) || Object.hasOwn(feedbackStates, key);
}

export function renderScreen(key, data, state) {
  if (Object.hasOwn(screens, key)) return screens[key](data, state);
  const [heading, message, label, to, loading] = feedbackStates[key];
  let controls = button(label, { to, style: 'soft' });
  if (key === 'permission') controls += secondary('Enter destination manually', 'search');
  return feedback(heading, message, controls, loading);
}
