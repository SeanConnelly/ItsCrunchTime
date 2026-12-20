// The Reports screen: the short-dated stock report for head office, with its decisions, and the season comparison.
import { esc, num, usd, day, longDay, addDays, pct1, part, sum, api, screen, header } from './common.js';

const DECISIONS = [['', 'Not decided'], ['Discount', 'Sell at a discount'], ['Donate', 'Donate'], ['WriteOff', 'Write off']];
let R = null, said = '', sel = 'short';
const reports = () => [{ id: 'short', name: 'Short-dated stock for head office', when: `Weekly, ${R.sentOn}s`, about: sentLine() }, { id: 'season', name: 'Season comparison', when: 'Once a season', about: 'The 2026 season beside a projection with the solution.' }];
const sentLine = () => R.lastSent ? `Last sent ${day(R.lastSent)} to ${R.recipient}.` : `Not sent yet. It goes to ${R.recipient}.`;
const fromHash = () => { const id = new URLSearchParams(location.hash.slice(1)).get('report'); if (id === 'short' || id === 'season') sel = id; };
const table = (cls, cols, rows) => `<table class="${cls}"><thead><tr>${cols.map(([t, n]) => `<th class="${n ? 'num' : ''}">${esc(t)}</th>`).join('')}</tr></thead><tbody>${rows.map(r => `<tr>${r.map((x, i) => `<td class="${cols[i][1] ? 'num' : ''}">${x}</td>`).join('')}</tr>`).join('')}</tbody></table>`;

function shortDated() {
  const t = R.total, f = R.frame;
  const choice = c => `<select class="ho" data-component="${esc(c.component)}" aria-label="Head office's decision for ${esc(part(c.name))}">${DECISIONS.map(([v, text]) => `<option value="${v}"${(c.decision?.decision || '') === v ? ' selected' : ''}${v === '' && c.decision ? ' disabled' : ''}>${text}</option>`).join('')}</select>`;
  return `<h2 class="ph">Short-dated stock on ${longDay(R.asOf)}</h2><p>${num(t.lots)} lots, ${num(t.units)} units, are short-dated. That is ${pct1(t.units / t.onHand * 100)} of stock on hand.</p><p>Short-dated stock expires before ${day(addDays(R.asOf, +f.shelfDays + 1))} and cannot ship to stores.</p>` +
    table('', [['Component'], ['Lots', 1], ['Units', 1], ['Earliest expiry'], ["Head office's decision"]], R.components.map(c => [esc(part(c.name)), num(c.lots), num(c.units), day(c.earliest), choice(c)])) +
    `<div class="tt">Expected to become short-dated</div><p>${num(R.becoming.length)} lots, ${num(sum(R.becoming.map(x => x.units)))} units, become short-dated this week. They can still ship until the day before the date shown.</p>` +
    table('', [['Component'], ['Lot expiry'], ['Units', 1], ['Short-dated from']], R.becoming.map(x => [esc(part(x.name)), day(x.expires), num(x.units), day(x.crosses)])) +
    (R.over.length ? `<div class="tt">Open orders that are not needed</div><p>${num(sum(R.over.map(x => x.cancelUnits)))} units on order, worth ${usd(sum(R.over.map(x => x.cancellable)))}, are not needed for store orders or the plan, and can be cancelled. Another ${usd(sum(R.over.map(x => x.review)))} could be needed. Review those orders before they ship.</p>` +
    table('', [['Component'], ['On order, units', 1], ['Value', 1], ['Can be cancelled', 1], ['To review', 1]], R.over.map(x => [esc(part(x.name)), num(x.onOrder), usd(x.value), usd(x.cancellable), usd(x.review)])) : '');
}
const season = () => '<h2 class="ph">Season comparison</h2><p class="note">The projected column is a projection worked out from the 2026 figures. It is not a result.</p>' +
  table('season', [['Measure'], [`Season 2026 (${R.season.period})`], ['Projected with the solution'], ['How it is worked out'], ['Season 2027']], R.season.rows.map(r => [...r.map(esc), 'Available after the 2027 season']));

function render(focus) {
  const list = reports(), r = list.find(x => x.id === sel), top = document.getElementById('ptop')?.scrollTop || 0;
  document.getElementById('page').innerHTML = header('reports', R.frame) + `<div class="counts"><span class="cnt" style="cursor:default">Reports <span class="n">${list.length}</span></span></div><div class="main"><div class="list rep"><div class="lh"><span>Report</span><span>How often</span></div><div aria-label="Reports" style="display:contents">` +
    list.map(x => `<a class="r" href="#report=${x.id}" data-id="${x.id}"${x.id === sel ? ' aria-current="true"' : ''}><span class="c1">${esc(x.name)}</span><span class="st">${esc(x.when)}</span><span class="l2">${esc(x.about)}</span></a>`).join('') + '</div></div>' +
    `<div class="panel"><div class="ptop rp" id="ptop" tabindex="-1" role="region" aria-label="Report"><div class="pl"><span>${esc(r.name)}</span><span class="ps">${esc(r.when)}</span></div>` +
    `<div class="go"><button class="btn" type="button" id="download">Download</button>${sel === 'short' ? '<button class="btn" type="button" id="send">Send</button>' : ''}<span id="said" role="status">${esc(said)}</span><span class="w">${sel === 'short' ? esc(sentLine()) : 'Not sent on a schedule.'}</span></div>${sel === 'short' ? shortDated() : season()}</div></div></div>`;
  document.getElementById('ptop').scrollTop = top; if (focus) document.querySelector(focus)?.focus({ preventScroll: true });
}
const refresh = screen({ every: 60, read: () => api('reports'), draw(data) { R = data; fromHash(); render(); } });

// Download: the report as a spreadsheet file
function download() {
  const cell = x => `"${String(x ?? '').replace(/"/g, '""')}"`, decided = Object.fromEntries(DECISIONS);
  const rows = sel === 'season' ? [['Measure', 'Season 2026', 'Projected with the solution', 'How it is worked out'], ...R.season.rows]
    : [['Component', 'Lots', 'Units', 'Earliest expiry', "Head office's decision"], ...R.components.map(c => [c.name, c.lots, c.units, c.earliest, decided[c.decision?.decision || '']]), [],
      ['Expected to become short-dated', 'Lot expiry', 'Units', 'Short-dated from'], ...R.becoming.map(x => [x.name, x.expires, x.units, x.crosses]), [], ['Open orders that are not needed', 'On order', 'Value', 'Can be cancelled', 'To review'], ...R.over.map(x => [x.name, x.onOrder, Math.round(x.value), Math.round(x.cancellable), Math.round(x.review)])];
  const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob(['\ufeff' + rows.map(r => r.map(cell).join(',')).join('\r\n')], { type: 'text/csv' }));
  a.download = `${sel === 'short' ? 'short-dated-stock' : 'season-comparison'}-${R.asOf}.csv`; a.click(); URL.revokeObjectURL(a.href);
}
document.getElementById('page').addEventListener('click', async e => {
  if (e.target.closest('#download')) { download(); said = 'Downloaded.'; render('#download'); }
  if (e.target.closest('#send')) {
    try { await api('reports/send', 'POST', {}); said = `Sent to ${R.recipient}.`; } catch (err) { said = `Not sent. ${err.message}`; }
    render('#send'); setTimeout(() => refresh(true), 1500); }
});
document.addEventListener('change', async e => {
  const s = e.target.closest('select.ho'); if (!s || !s.value) return; s.disabled = true;
  try { await api('headoffice', 'POST', { component: s.dataset.component, decision: s.value }); said = `Decision recorded for ${part(R.components.find(c => c.component === s.dataset.component).name)}.`; } catch (err) { said = `Not recorded. ${err.message}`; }
  s.blur(); setTimeout(() => refresh(true), 1500);
});
addEventListener('hashchange', () => { if (!R) return; fromHash(); said = ''; render(`.r[data-id="${sel}"]`); });
