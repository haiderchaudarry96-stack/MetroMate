import { button, dialog, feedback, toast } from './components.js';
import { createNavigation } from './navigation.js';
import { isScreen, renderScreen } from './screens.js';

const app = document.querySelector('#app');
const announcement = document.querySelector('#announcement');
const state = {
  role: 'student',
  identifier: '',
  origin: 'FAST-NUCES • Faisalabad',
  destination: 'GTS Chowk  Faisalabad',
  budgetOrigin: 'FAST Main Gate',
  budgetDestination: 'Clock Tower',
  amount: 'PKR 200',
  preferences: [],
  message: 'How do I get to Clock Tower?',
  cleared: false,
  saved: false,
  notificationsRead: false
};
let pending;
let data;
const navigation = createNavigation(isScreen, render);

function showMessage(message) {
  announcement.textContent = '';
  requestAnimationFrame(() => { announcement.textContent = message; });
}

function render(key, { focus = true } = {}) {
  window.clearTimeout(pending);
  if (!data) return;
  const visible = key === 'map' && !navigator.onLine ? 'map-offline' :
    key === 'offline' && state.cleared && !state.saved ? 'offline-empty' :
    key === 'notifications' && state.notificationsRead ? 'notifications-empty' : key;
  app.dataset.screen = visible;
  app.innerHTML = renderScreen(visible, data, state);
  const heading = app.querySelector('#screen-title');
  document.title = heading && visible !== 'splash' ? heading.textContent + ' | MetroMate' : 'MetroMate';
  if (focus && heading) heading.focus({ preventScroll: true });
  if (visible === 'splash') {
    pending = window.setTimeout(() => navigation.open('onboarding', { replace: true }), 2800);
  }
}

function loading(screen, destination, complete) {
  const origin = navigation.current();
  navigation.open(screen);
  pending = window.setTimeout(() => {
    complete?.();
    if (destination === origin) navigation.back(destination);
    else navigation.open(destination, { replace: true });
  }, 650);
}

function showDialog(title, message, cancel, confirm, action) {
  app.insertAdjacentHTML('beforeend', dialog(title, message, cancel, confirm, action));
  const overlay = app.querySelector('dialog:last-child');
  overlay.addEventListener('close', () => overlay.remove(), { once: true });
  overlay.showModal();
}

function showToast(title, message, undo) {
  app.querySelector('.toast')?.remove();
  app.insertAdjacentHTML('beforeend', toast(title, message, undo));
  showMessage(title + '. ' + message);
}

const actions = {
  save(button) {
    state.saved = true;
    button.setAttribute('aria-pressed', 'true');
    showToast('Route saved', 'Saved to your favourites.', true);
  },
  'undo-save'() {
    state.saved = false;
    app.querySelector('[data-action="save"]')?.setAttribute('aria-pressed', 'false');
    app.querySelector('.toast')?.remove();
    app.querySelector('[data-action="save"]')?.focus();
    showMessage('Route removed from favourites.');
  },
  'dismiss-toast'() {
    app.querySelector('.toast')?.remove();
    app.querySelector('[data-action="save"], [data-action="clear"]')?.focus();
  },
  logout() {
    showDialog('Log out?', 'You can sign in again whenever you need MetroMate.', 'Cancel', 'Log out', 'confirm-logout');
  },
  'confirm-logout'() {
    state.identifier = '';
    state.role = 'student';
    navigation.open('login', { replace: true });
  },
  clear() {
    showDialog('Clear saved data?', 'Cached route information will be removed from this device.', 'Cancel', 'Clear cache', 'confirm-clear');
  },
  'confirm-clear'() {
    state.cleared = true;
    state.saved = false;
    render('settings');
    showToast('Cache cleared', 'Cached data has been removed.');
  },
  support() {
    showDialog('MetroMate help', 'Try the sample login 24F-0777, or go to Routes to try the transit demonstration.', 'Close', 'Go to Routes', 'open-routes');
  },
  'open-routes'() { navigation.open('search'); },
  language() {
    showDialog('Language', 'MetroMate is available in English.', 'Cancel', 'Done', 'settings-done');
  },
  'settings-done'() { navigation.open('settings-saved'); },
  profile() {
    showDialog('Demo profile', 'This profile shows sample student information.', 'Cancel', 'Done', 'settings-done');
  },
  voice() {
    showDialog('Voice input demo', 'Type your question to try the sample travel response.', 'Close', 'Type a message', 'focus-message');
  },
  'focus-message'() {
    app.querySelector('dialog')?.addEventListener('close', () => app.querySelector('#message')?.focus(), { once: true });
  },
  'admin-edit'() {
    showDialog('Demo route management', 'The sample route list previews the edit and deactivate controls.', 'Cancel', 'Done', 'close-dialog');
  },
  'admin-add'() {
    showDialog('Demo route management', 'The sample list previews adding a route.', 'Cancel', 'Done', 'close-dialog');
  },
  'close-dialog'() {}
};

app.addEventListener('click', event => {
  const action = event.target.closest('[data-action]');
  if (action) {
    actions[action.dataset.action]?.(action);
    return;
  }
  const link = event.target.closest('a[href^="#"]');
  if (!link || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
  event.preventDefault();
  const destination = link.getAttribute('href').slice(1);
  if (link.dataset.destination) state.destination = link.dataset.destination;
  if (destination === 'notifications-empty') state.notificationsRead = true;
  const isLoading = navigation.current().endsWith('-loading');
  if (isLoading) window.clearTimeout(pending);
  if (link.hasAttribute('data-back') || isLoading) navigation.back(destination);
  else navigation.open(destination);
});

app.addEventListener('input', event => {
  const input = event.target;
  const fields = {
    identifier: 'identifier', origin: 'origin', destination: 'destination',
    'budget-origin': 'budgetOrigin', 'budget-destination': 'budgetDestination', 'budget-amount': 'amount'
  };
  if (Object.hasOwn(fields, input.name)) state[fields[input.name]] = input.value;
  if (input.name === 'role') state.role = input.value;
  if (input.name === 'preference') {
    state.preferences = [...input.form.querySelectorAll('input[name="preference"]:checked')].map(item => item.value);
  }
  if (input.hasAttribute('aria-invalid')) input.removeAttribute('aria-invalid');
  const error = input.form?.querySelector('.form-error');
  if (error && !input.form.querySelector('[aria-invalid]')) error.hidden = true;
});

function showFieldError(input, message) {
  const error = input.form.querySelector('.form-error');
  if (!error.id) error.id = input.form.id + '-error';
  input.setAttribute('aria-invalid', 'true');
  input.setAttribute('aria-describedby', error.id);
  error.hidden = false;
  error.textContent = message;
  input.focus();
}

const formActions = {
  'login-form'(form) {
    if (state.role === 'driver' || state.role === 'admin') {
      navigation.open(state.role);
      return;
    }
    const value = form.elements.identifier.value.trim();
    const sampleId = /^[0-9]{2}[a-z]-?[0-9]{4}$/i;
    const phone = /^03[0-9]{9}$/;
    navigation.open(sampleId.test(value) || phone.test(value.replace(/\s/g, '')) ? 'home' : 'login-error');
  },
  'signup-form'(form) {
    const name = form.elements['full-name'];
    const id = form.elements['university-id'];
    const phone = form.elements.mobile;
    if (!name.value.trim()) showFieldError(name, 'Enter your full name.');
    else if (!/^[0-9]{2}[a-z]-?[0-9]{4}$/i.test(id.value.trim())) showFieldError(id, 'Enter a university ID such as 24F-0777.');
    else if (!/^03[0-9]{9}$/.test(phone.value.replace(/\s/g, ''))) showFieldError(phone, 'Enter an 11-digit mobile number starting with 03.');
    else navigation.open('signup-success');
  },
  'search-form'(form) {
    const origin = form.elements.origin;
    const destination = form.elements.destination;
    if (!origin.value.trim()) showFieldError(origin, 'Enter your starting point.');
    else if (!destination.value.trim()) showFieldError(destination, 'Enter a destination.');
    else loading('route-loading', 'results');
  },
  'budget-form'(form) {
    const origin = form.elements['budget-origin'];
    const destination = form.elements['budget-destination'];
    const input = form.elements['budget-amount'];
    const text = input.value.trim().replace(/^PKR\s*/i, '');
    const amount = Number(text);
    if (!origin.value.trim()) showFieldError(origin, 'Enter your starting point.');
    else if (!destination.value.trim()) showFieldError(destination, 'Enter a destination.');
    else if (!/^\d+(?:\.\d{1,2})?$/.test(text) || !Number.isFinite(amount) || amount <= 0) navigation.open('budget-error');
    else navigation.open(amount === 50 ? 'budget-help' : 'affordable');
  },
  'assistant-form'(form) {
    const message = form.elements.message.value.trim();
    if (!message) {
      form.elements.message.focus();
      return;
    }
    loading('assistant-loading', 'assistant', () => { state.message = message; });
  }
};

app.addEventListener('submit', event => {
  const handler = formActions[event.target.id];
  if (!handler) return;
  event.preventDefault();
  handler(event.target);
});

async function start() {
  try {
    const response = await fetch('./data/demo.json');
    if (!response.ok) throw new Error('Sample data request failed.');
    data = await response.json();
    render(navigation.current(), { focus: false });
  } catch {
    app.innerHTML = feedback('Something went wrong', 'We couldn’t load your travel information. Open MetroMate from a local web server or try again.',
      button('Try Again', { action: 'reload', style: 'soft' }));
  }
}
actions.reload = () => location.reload();
start();
