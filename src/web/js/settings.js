// The Settings screen: what the warehouse is expected to change, the suppliers, who is asked, and the connections.
import { esc, num, day, addDays, api, screen, header, holds, roleName, MANAGER } from './common.js';

let F = null; const msg = {}, draft = {};
const word = v => ({ request: 'Send a request', telephone: 'Telephone' })[v] || v;
const stamp = c => `${day(c.at)} ${c.at.slice(11, 16)}, ${c.by}`;
const last = c => c ? `${stamp(c)}: ${word(c.was) || 'empty'} to ${word(c.now) || 'empty'}` : 'Not changed';
const save = id => `<div class="sv"><button class="btn pri" type="submit">Save</button><span class="msg${msg[id]?.bad ? ' bad' : ''}" role="status">${msg[id] ? esc(msg[id].text) : ''}</span></div>`;
// an input says what it changes: a setting, or a row of a lookup table
const setting = n => `data-setting="${n}"`, row = (table, key) => `data-table="${table}" data-key="${esc(key)}"`;
const number = (s, to, name) => `<input type="number" min="${s.min}" max="${s.max}" step="1" value="${esc(s.value)}" ${to} data-label="${esc(name)}" aria-label="${esc(name)}">`;

function groups(f) {
  const s = f.settings, line = (id, name, about, unit) => ({ s: s[id], to: setting(id), name, about, unit });
  return [
    { id: 'stock', name: 'Stock', rows: [
      line('ShelfDays', 'Days before expiry that stock cannot ship', 'Stock this close to its expiry is short-dated and is not picked. Takes effect within a minute.', 'days'),
      line('SaveWindowDays', 'Days ahead to warn that a lot will become short-dated', 'A lot that crosses the line within this many days is raised to ship first. Takes effect within a minute.', 'days'),
      line('ShortageWindowDays', 'Days ahead to check for a shortage', 'Stock and inbound are checked against orders and the plan this far ahead. Takes effect within a minute.', 'days'),
      line('NewGoodsDays', 'Fewest days that new goods keep', 'How long new goods keep is not recorded. An order line is offered for cancelling only if it is not needed at this life or a longer one. Check the date label when goods arrive. Takes effect within a minute.', 'days'),
      line('ChartDays', 'Days shown on a component chart', `${s.ChartDays.value} days reaches ${day(addDays(f.asOf, s.ChartDays.value - 1))}. Takes effect at once.`, 'days')] },
    { id: 'late', name: 'Lateness', rows: [
      line('ToleranceDays', 'Days late before an order, a line or a store delivery is raised', 'Anything later than this is raised as a problem. Takes effect within a minute.', 'days'),
      line('NoScanDays', 'Days without a carrier scan before a shipment is treated as unaccounted for', 'After this many days with no scan the warehouse manager is asked. Takes effect at the next check.', 'days')] },
    { id: 'hum', name: 'Humidity', rows: [
      { s: f.humidity.limit, to: row('HumidityLimit', f.humidity.location + ':limit'), name: 'Limit, percent relative humidity', about: 'A forecast day or a measured reading above this is raised. Takes effect at the next forecast or reading.', unit: '%' },
      { s: f.humidity.days, to: row('HumidityLimit', f.humidity.location + ':days'), name: 'Days above the limit before an issue is raised', about: 'A forecast spell shorter than this raises nothing. Takes effect at the next forecast.', unit: 'days' },
      { cats: f.categories, name: 'Product categories that are sensitive', about: 'Stock and inbound of these categories are named on a humidity issue. Takes effect at the next forecast.', changed: f.humidity.changed }] },
  ];
}
function settingRow(r) {
  const name = `<td class="nm">${esc(r.name)}<span class="ds">${esc(r.about)}</span></td>`;
  if (!r.cats) return `<tr>${name}<td class="nw">${number(r.s, r.to, r.name)}<span class="unit">${r.unit}</span></td><td class="mid nw">${r.s.installed}</td><td class="mid nw">${r.s.min} to ${r.s.max}</td><td class="ch">${esc(last(r.s.changed))}</td></tr>`;
  const c = r.changed, changed = c ? `${stamp(c)}: ${c.name.split(':').pop()} ${+c.now ? 'added' : 'removed'}` : 'Not changed';
  return `<tr>${name}<td><span class="cats">${r.cats.map(x => `<label><input type="checkbox" ${row('HumiditySensitive', 'category:' + x.name)}${x.sensitive ? ' checked' : ''}>${esc(x.name)}</label>`).join('')}</span></td><td class="mid">Candy, Cookies</td><td></td><td class="ch">${esc(changed)}</td></tr>`;
}
const group = g => `<form class="grp" data-group="${g.id}" novalidate><h2>${g.name}</h2><table><thead><tr><th>Setting</th><th>Value</th><th>Installed</th><th>Allowed</th><th>Last change</th></tr></thead><tbody>${g.rows.map(settingRow).join('')}</tbody></table>${save(g.id)}</form>`;

const answerTime = m => m === '' ? '' : m < 1 ? 'under 1 min' : m < 60 ? `${m} min` : `${(m / 60).toFixed(1)} h`;
function suppliers() {
  const line = s => `<tr><td>${esc(s.name)}</td><td><select ${row('SupplierContact', s.id + ':method')} aria-label="How to contact ${esc(s.name)}">${['request', 'telephone'].map(m => `<option value="${m}"${s.method === m ? ' selected' : ''}>${word(m)}</option>`).join('')}</select></td>` +
    `<td class="num">${number({ value: s.hours, min: 1, max: 168 }, row('SupplierContact', s.id + ':hours'), 'Hours to wait for ' + s.name)}</td><td><input type="text" maxlength="40" value="${esc(s.phone)}" ${row('SupplierContact', s.id + ':phone')} aria-label="Telephone number of ${esc(s.name)}"></td>` +
    `<td class="num">${num(s.sent)}</td><td class="num">${num(s.answered)}</td><td class="num">${answerTime(s.minutes)}</td><td class="mid">${esc(last(s.changed))}</td></tr>`;
  return '<form class="grp" data-group="sup" novalidate><h2>Suppliers</h2><div class="lead"><p><span class="nm">How to contact.</span> IRIS sends a request about a late line, or the buyer telephones. Installed: Send a request. Takes effect at the next late line.</p>' +
    '<p><span class="nm">Hours to wait for a reply.</span> After this the buyer is asked. Installed: 24. Allowed: 1 to 168. Takes effect at the next request.</p><p><span class="nm">Telephone number.</span> Shown to the buyer for a supplier set to Telephone. Takes effect at once.</p></div>' +
    '<table><thead><tr><th>Supplier</th><th>How to contact</th><th class="num">Hours to wait</th><th>Telephone number</th><th class="num">Requests sent</th><th class="num">Answered</th><th class="num">Average time to answer</th><th>Last change</th></tr></thead><tbody>' + F.suppliers.map(line).join('') + `</tbody></table>${save('sup')}</form>`;
}
function who() {
  const line = w => `<tr><td>${esc(w.kind)}</td><td><select ${row('WhoIsAsked', w.kind)} aria-label="Role for ${esc(w.kind)}">${F.roleNames.map(r => `<option value="${esc(r)}"${r === w.role ? ' selected' : ''}>${esc(roleName(r))}</option>`).join('')}</select></td><td class="mid">${esc(roleName(w.installed))}</td><td class="mid">${esc(last(w.changed))}</td></tr>`;
  return '<form class="grp" data-group="who" novalidate><h2>Who is asked</h2><div class="lead"><p>The role that is asked about each kind of problem. Takes effect at the next issue.</p></div><table><thead><tr><th>Kind of problem</th><th>Role</th><th>Installed</th><th>Last change</th></tr></thead><tbody>' + F.who.map(line).join('') + `</tbody></table>${save('who')}</form>`;
}
function connections() {
  const line = c => `<tr><td>${esc(c.system)}</td><td class="${c.answering ? 'mid' : 'down'}">${c.answering ? (c.last ? 'Answering' : 'Not used yet') : `Not answering since ${esc(c.since)}`}</td><td class="nw">${esc(c.last)}</td><td class="num">${num(c.today)}</td><td class="num">${num(c.waiting)}</td></tr>`;
  return '<h2 class="sechd">Connections</h2><div class="grp con"><div class="lead"><p>The outside systems IRIS exchanges messages with. Addresses and credentials are changed in the Management Portal by an administrator.</p></div><table><thead><tr><th>System</th><th>State</th><th>Last contact</th><th class="num">Messages today</th><th class="num">Waiting</th></tr></thead><tbody>' + F.connections.map(line).join('') + '</tbody></table></div>';
}

const INPUTS = '[data-setting], [data-table]', idOf = i => i.dataset.setting || `${i.dataset.table}:${i.dataset.key}`, valueOf = i => i.type === 'checkbox' ? (i.checked ? '1' : '0') : i.value.trim();
function render() {
  const top = document.querySelector('.sett')?.scrollTop || 0;
  document.getElementById('page').innerHTML = header('settings', F) + '<div class="counts"><span class="cnt" style="cursor:default">Settings</span></div>' +
    (holds(F, MANAGER) ? `<div class="sett" tabindex="-1">${suppliers()}${groups(F).map(group).join('')}${who()}${connections()}</div>` : '<div class="sett"><div class="grp"><p>Settings are for the warehouse manager.</p></div></div>');
  // what was typed and not saved stays
  for (const i of document.querySelectorAll(INPUTS)) { const d = draft[idOf(i)]; if (d === undefined) continue; if (i.type === 'checkbox') i.checked = d === '1'; else i.value = d; }
  document.querySelector('.sett').scrollTop = top;
}
screen({ every: 60, read: () => api('settings'), draw(data) { F = data; render(); } });
document.addEventListener('input', e => { if (e.target.matches(INPUTS)) draft[idOf(e.target)] = valueOf(e.target); });

// Save, one per group: every number must be inside its range, else nothing is saved. IRIS checks it again.
document.getElementById('page').addEventListener('submit', async e => {
  const f = e.target.closest('form.grp'); if (!f) return; e.preventDefault(); const id = f.dataset.group, inputs = [...f.querySelectorAll(INPUTS)];
  const bad = inputs.find(i => i.type === 'number' && (!/^\d+$/.test(i.value) || +i.value < +i.min || +i.value > +i.max));
  if (bad) {
    msg[id] = { bad: true, text: `${bad.dataset.label} must be a whole number from ${bad.min} to ${bad.max}.` }; const key = idOf(bad); render();
    const again = [...document.querySelectorAll(INPUTS)].find(i => idOf(i) === key); again.setAttribute('aria-invalid', 'true'); again.focus(); return;
  }
  const changes = inputs.filter(i => idOf(i) in draft).map(i => i.dataset.setting ? { setting: i.dataset.setting, value: valueOf(i) } : { table: i.dataset.table, key: i.dataset.key, value: valueOf(i) });
  try {
    if (changes.length) F = await api('settings', 'PUT', changes);
    for (const i of inputs) delete draft[idOf(i)];
    msg[id] = { text: changes.length ? `Saved ${F.readAt}.` : 'Nothing was changed.' };
  } catch (err) { msg[id] = { bad: true, text: err.message }; }
  render();
});
