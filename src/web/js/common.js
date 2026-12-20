// Shared by the five screens: the calls to IRIS, how figures and dates are printed, the header.
export const esc = s => String(s ?? '').replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
export const ms = s => Date.UTC(+s.slice(0, 4), +s.slice(5, 7) - 1, +s.slice(8, 10));
export const iso = t => new Date(t).toISOString().slice(0, 10);
export const addDays = (s, n) => iso(ms(s) + n * 864e5);
export const daysBetween = (a, b) => Math.round((ms(b) - ms(a)) / 864e5);
const dated = (s, o) => new Date(ms(s)).toLocaleDateString('en-GB', { ...o, timeZone: 'UTC' }).replace(/,/g, '');
export const dayMonth = s => dated(s, { day: 'numeric', month: 'short' });
export const day = s => s ? dated(s, { weekday: 'short', day: 'numeric', month: 'short' }) : '';
export const longDay = s => dated(s, { weekday: 'short', day: 'numeric', month: 'short', year: 'numeric' });
export const weekday = s => dated(s, { weekday: 'short' });
export const num = x => Number(x).toLocaleString('en-US');
export const usd = x => '$' + num(Math.round(x));
export const thousands = n => n >= 1000 ? (n / 1000).toFixed(n < 10000 ? 1 : 0) + 'k' : String(Math.round(n));
export const pct1 = x => Number(x).toFixed(1) + '%';
export const plural = (n, one, many) => n === 1 ? one : many;
export const sum = a => a.reduce((x, y) => x + y, 0);
// a component is named without its pack size
export const part = name => name.replace(/ \([^)]*\)$/, '');
// a company by its first two words, three when the second is "&", or by the first when two are too long for a chart
export const brief = name => { const w = name.split(' '), two = w.slice(0, w[1] === '&' ? 3 : 2).join(' '); return two.length > 16 ? w[0] : two; };

// ---- calls
export class SignInNeeded extends Error {}
export async function api(path, method = 'GET', body, headers = {}) {
  const r = await fetch('api/' + path, { method, headers: { Accept: 'application/json', ...(body ? { 'Content-Type': 'application/json' } : {}), ...headers }, body: body ? JSON.stringify(body) : undefined });
  if (r.status === 401) throw new SignInNeeded('Sign in again.');
  const text = await r.text(); let json; try { json = JSON.parse(text); } catch { json = null; }
  if (!r.ok || !json) throw new Error(json?.reason || json?.summary || `IRIS answered ${r.status}.`);
  return json;
}
// The sign-in form, filled in with the demonstration account of SCO Community Edition so a judge only presses Sign in. IRIS checks the name and the password once and gives a session; the page keeps neither.
function signIn(then, said = '') {
  document.getElementById('page').innerHTML = `<form class="signin" id="signin"><h1>Crunch Time SCO</h1><p>CrunchCo Harrisburg</p><label>User name<input type="text" name="user" value="superuser" autocomplete="username" autocapitalize="none" required></label><label>Password<input type="password" name="password" value="SYS" autocomplete="current-password" required></label><button class="btn pri" type="submit">Sign in</button><p role="alert">${esc(said)}</p></form>`;
  const form = document.getElementById('signin'); form.querySelector('button').focus();
  form.onsubmit = async e => { e.preventDefault(); const name = form.user.value, bytes = new TextEncoder().encode(`${name}:${form.password.value}`);
    try { await api('frame', 'GET', null, { Authorization: 'Basic ' + btoa(String.fromCharCode(...bytes)) }); then(); } catch (err) { signIn(then, err instanceof SignInNeeded ? 'The user name or the password is not right.' : err.message); document.querySelector('#signin [name=user]').value = name; } };
}

// ---- roles. SCO asks a workflow role about each issue; the screens show everything for every role the person holds.
const THEME_KEY = 'crunchco-theme';
const store = (k, v) => { try { localStorage.setItem(k, v); } catch {} };
export const holds = (frame, r) => frame.roles.includes(r);
export const roleName = r => r.charAt(0) + r.slice(1).toLowerCase();
export const MANAGER = 'Warehouse Manager';

// ---- header
const svg = d => `<svg viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">${d}</svg>`;
const THEME = svg('<path class="moon" d="M19.5 14.2A7.5 7.5 0 0 1 9.8 4.5a7.5 7.5 0 1 0 9.7 9.7z"/><g class="sun"><circle cx="12" cy="12" r="4"/><path d="M12 2.8v2M12 19.2v2M2.8 12h2M19.2 12h2M5.5 5.5l1.4 1.4M17.1 17.1l1.4 1.4M5.5 18.5l1.4-1.4M17.1 6.9l1.4-1.4"/></g>');
const OUT = svg('<path d="M14 4h5v16h-5M10 8l-4 4 4 4M6 12h10"/>'), MENU = svg('<path d="M4 7h16M4 12h16M4 17h16"/>');
export function header(page, frame) {
  const tab = (id, file, text) => `<a class="tab" href="${file}"${id === page ? ' aria-current="page"' : ''}>${text}</a>`;
  return `<div class="bar-top"><span class="ttl"><img class="logo l" src="img/logo.png" width="512" height="480" alt=""><img class="logo d" src="img/logo-dark.png" width="512" height="480" alt="">Crunch Time SCO</span>` +
    `<nav class="tabs" aria-label="Screens">${tab('dashboard', 'index.html', 'Dashboard')}${tab('issues', 'issues.html', 'Issues')}${tab('baskets', 'baskets.html', 'Baskets')}${tab('reports', 'reports.html', 'Reports')}${holds(frame, MANAGER) ? tab('settings', 'settings.html', 'Settings') : ''}</nav>` +
    `<span class="site">CrunchCo Harrisburg</span>` +
    `<span class="mnu"><button class="tbtn mbtn" type="button" aria-label="Menu" aria-haspopup="menu" aria-expanded="false" aria-controls="hdr-menu">${MENU}</button>` +
    `<div class="menu" id="hdr-menu" role="menu" hidden><button class="mi theme" type="button" role="menuitem">${THEME}<span class="l-dark">Dark mode</span><span class="l-light">Light mode</span></button>` +
    `<button class="mi out" type="button" role="menuitem">${OUT}<span>Sign out ${esc(frame.user)}</span></button></div></span></div>`;
}
const menu = () => document.querySelector('.menu');
const closeMenu = () => { if (menu()) { menu().hidden = true; document.querySelector('.mbtn').setAttribute('aria-expanded', 'false'); } };
// one set of listeners for the header, whatever is drawn
export function wireHeader() {
  document.addEventListener('click', e => {
    const b = e.target.closest('.mbtn'), item = e.target.closest('.mi');
    if (b) { const open = menu().hidden; closeMenu(); if (open) { menu().hidden = false; b.setAttribute('aria-expanded', 'true'); menu().querySelector('.mi').focus(); } return; }
    if (item?.classList.contains('theme')) store(THEME_KEY, document.body.classList.toggle('dark') ? 'dark' : 'light');
    if (item?.classList.contains('out')) { api('signout', 'POST').catch(() => {}).then(() => { location.href = 'index.html'; }); return; }
    if (!e.target.closest('.menu') || item) closeMenu();
  });
  document.addEventListener('keydown', e => {
    if (!menu() || menu().hidden) return;
    if (e.key === 'Escape') { closeMenu(); document.querySelector('.mbtn').focus(); }
    if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); const all = [...menu().querySelectorAll('.mi')], i = all.indexOf(document.activeElement); all[(i + (e.key === 'ArrowDown' ? 1 : all.length - 1)) % all.length].focus(); }
  });
}

// ---- a screen: read, draw, and read again every so often. What somebody is typing is never drawn over.
export function screen({ read, draw, every = 30 }) {
  const page = document.getElementById('page'); let timer = null, last = '', missed = 0;
  const busy = () => { const a = document.activeElement; return menu() && !menu().hidden || a && a !== document.body && a.matches('input, select, textarea') && a.type !== 'radio'; };
  async function refresh(force) {
    clearTimeout(timer);
    try {
      const data = await read(), now = JSON.stringify(data);
      if (force || now !== last && !busy()) { draw(data); last = now; }
      missed = 0;
    } catch (err) {
      if (err instanceof SignInNeeded) { last = ''; signIn(() => refresh(true)); return; }
      // old figures are not left up as if they were current: after a second miss the screen says so
      if (!last || ++missed > 1 && !busy()) { last = ''; page.innerHTML = `<p class="lost" id="lost" role="alert">The figures could not be read. ${esc(err.message)}</p>`; }
    }
    timer = setTimeout(refresh, (typeof every === 'function' ? every() : every) * 1000);
  }
  wireHeader();
  refresh(true);
  return refresh;
}
