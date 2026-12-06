export function escapeHTML(value = '') {
  return String(value).replace(/[&<>"']/g, character => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'
  })[character]);
}

export function icon(name) {
  return `<img class="icon icon-${name}" src="./assets/icons/${name}.svg" alt="">`;
}

export function button(label, { to, action, style = 'primary', className = '', submit = false } = {}) {
  const classes = `button button-${style} ${className}`;
  if (to) return `<a class="${classes}" href="#${to}">${label}</a>`;
  return `<button class="${classes}" type="${submit ? 'submit' : 'button'}"${action ? ` data-action="${action}"` : ''}>${label}</button>`;
}

export function field(label, name, { value = '', placeholder = '', inputmode = 'text', autocomplete = 'off' } = {}) {
  return `<label class="field" for="${name}"><span>${label}</span>
    <input id="${name}" name="${name}" value="${escapeHTML(value)}" placeholder="${escapeHTML(placeholder)}"
      inputmode="${inputmode}" autocomplete="${autocomplete}" maxlength="100">
  </label>`;
}

export function statusBar(time = '10:02') {
  return `<div class="status-bar" aria-hidden="true"><span>${time}</span><span class="status-icons"></span></div>`;
}

export function header(title, { back = 'home', style = 'plain', right = '' } = {}) {
  const arrow = style === 'circle' ? icon('back-circle') : style === 'simple' ? icon('back') : '←';
  return `<header class="header header-${style}">
    <a class="back" href="#${back}" data-back aria-label="Go back">${arrow}</a>
    <h1 id="screen-title" tabindex="-1">${title}</h1>${right}
  </header>`;
}

const tabs = [
  ['home', 'home', 'home'], ['search', 'routes', 'Routes'],
  ['notifications', 'alerts', 'Notifications'], ['settings', 'settings', 'settings']
];

export function bottomNav(active) {
  return `<nav class="bottom-nav" aria-label="Main navigation">${tabs.map(([to, name, label]) =>
    `<a href="#${to}"${active === to ? ' aria-current="page"' : ''}>${icon(name)}<span>${label}</span></a>`
  ).join('')}</nav>`;
}

export function shell(content, { title, back, headerStyle, time = '10:02', nav = 'search', theme = '', right } = {}) {
  return `${time ? statusBar(time) : '<div class="top-space" aria-hidden="true"></div>'}
    ${title ? header(title, { back, style: headerStyle, right }) : ''}
    <main class="content ${theme}" id="main-content" aria-labelledby="screen-title">${content}</main>
    ${nav ? bottomNav(nav) : ''}`;
}

export function map(variant) {
  const illustration = variant === 'onboarding' ? 'onboarding' : 'bus-map';
  return `<figure class="map map-${variant}" aria-label="Schematic demonstration map for Bus 24">
    <img class="map-art" src="./assets/images/${illustration}.png" alt="">
    <div class="map-path" aria-hidden="true">
      <span class="map-leg leg-one"></span><span class="map-leg leg-two"></span><span class="map-leg leg-three"></span>
      <i class="map-stop stop-one">${icon('stop')}</i><i class="map-stop stop-two">${icon('stop')}</i>
      <i class="map-stop stop-three">${icon('stop')}</i><i class="map-stop stop-four">${icon('stop')}</i>
      <span class="map-bus"><small>Bus 24</small>${icon('bus')}</span>
    </div>
    <figcaption>Schematic demo • no live GPS</figcaption>
  </figure>`;
}

export function routeCard([name, meta, fare, label, description, link, to], index) {
  const inner = `<div class="result-heading">
    <span class="tile">${String(index + 1).padStart(2, '0')}</span>
    <div><strong>${name}</strong><small>${meta}</small></div>
  </div><div class="result-fare"><strong>${fare}</strong><span class="badge">${label}</span></div>
  <small>${description}</small><span class="text-action">${link}${to ? ' ›' : ''}</span>`;
  return to ? `<a class="card result-card" href="#${to}">${inner}</a>` :
    `<article class="card result-card warning">${inner}</article>`;
}

export function optionCard([name, meta, description, walking, note, link, to], warning = false) {
  return `<a href="#${to}" class="card option-card${warning ? ' warning' : ''}">
    <strong>${name}</strong><span class="route-meta">${meta}</span>
    <small>${description}<br>${walking}<br>${note}</small><span class="text-action">${link}</span>
  </a>`;
}

export function feedback(title, message, controls, loading = false) {
  return `<main class="content feedback" aria-labelledby="screen-title">
    <div class="feedback-brand">MetroMate</div>
    <section class="feedback-card"${loading ? ' role="status" aria-live="polite"' : ''}>
      <h1 id="screen-title" tabindex="-1">${title}</h1><p>${message}</p>
      ${loading ? '<span class="spinner" aria-hidden="true"></span>' : ''}
    </section><div class="feedback-actions">${controls}</div>
  </main>`;
}

export function dialog(title, message, cancel, confirm, action) {
  return `<dialog class="dialog" aria-labelledby="dialog-title"><form method="dialog">
    <h2 id="dialog-title">${title}</h2><p>${message}</p>
    <div class="actions"><button class="button button-muted" value="cancel" autofocus>${cancel}</button>
    <button class="button button-soft" value="confirm" data-action="${action}">${confirm}</button></div>
  </form></dialog>`;
}

export function toast(title, message, undo = false) {
  return `<section class="toast" aria-label="${title}">
    <h2>${title}</h2><p>${message}</p><div class="toast-actions">
      ${undo ? button('Undo', { action: 'undo-save', style: 'text' }) : ''}
      ${button('Done', { action: 'dismiss-toast', style: 'text' })}
    </div></section>`;
}
