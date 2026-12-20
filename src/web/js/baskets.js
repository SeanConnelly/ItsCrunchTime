// The Baskets screen: can each day's baskets go out, and if not, which component they are waiting for. IRIS gives the days (/baskets).
import { esc, num, day, dayMonth, part, plural, sum, addDays, api, screen, header } from './common.js';

const VIEWS = [['plan', 'The demand plan'], ['recent', 'What stores order now']];
let B = null, view = 'plan', on = '';
const name = id => part(B.names[id] || id), waits = d => d.wanted - d.out;

// one bar for each day: green goes out, amber waits. The dotted line is the last day a shortage is raised for
function bars(days) {
  const W = 1000, H = 250, m = { l: 44, r: 8, t: 24, b: 24 }, w = (W - m.l - m.r) / days.length, h = H - m.t - m.b, top = Math.max(...days.map(d => d.wanted), 1) * 1.05;
  const step = [10, 20, 50, 100, 200, 500, 1000].find(s => top / s <= 5) || 2000, r1 = v => Math.round(v * 10) / 10, y = v => r1(m.t + h - v / top * h), x = i => r1(m.l + i * w);
  let grid = ''; for (let v = 0; v <= top; v += step) grid += `<line class="${v ? 'grid' : 'zero'}" x1="${m.l}" x2="${W - m.r}" y1="${y(v)}" y2="${y(v)}"/><text x="${m.l - 6}" y="${y(v) + 3.5}" text-anchor="end">${num(v)}</text>`;
  const labels = days.map((d, i) => i % 7 ? '' : `<text x="${x(i) + w / 2}" y="${H - 7}" text-anchor="middle">${dayMonth(d.date)}</text>`).join('');
  const shape = days.map((d, i) => `<rect class="out" x="${x(i) + 1.5}" width="${r1(w - 3)}" y="${y(d.out)}" height="${r1(y(0) - y(d.out))}"/>${waits(d) ? `<rect class="wait" x="${x(i) + 1.5}" width="${r1(w - 3)}" y="${y(d.wanted)}" height="${r1(y(d.out) - y(d.wanted))}"/>` : ''}`).join('');
  const hit = days.map((d, i) => `<rect class="hit" tabindex="0" role="button" data-day="${d.date}" aria-pressed="${on === d.date}" aria-label="${esc(`${day(d.date)}: ${num(d.wanted)} baskets wanted, ${num(d.out)} go out`)}" x="${x(i)}" width="${r1(w)}" y="${m.t}" height="${h}"><title>${esc(`${day(d.date)}: ${num(d.out)} of ${num(d.wanted)} go out`)}</title></rect>`).join('');
  const last = days.findIndex(d => d.date === B.checkedTo), cut = x(last + 1);
  return `<svg class="bars" viewBox="0 0 ${W} ${H}" role="group" aria-label="Baskets wanted each day">${grid}<text x="${m.l - 6}" y="11" text-anchor="end">baskets</text>${shape}${labels}${last < 0 ? '' : `<line class="chk" x1="${cut}" x2="${cut}" y1="15" y2="${H - m.b}"/><text class="chkt" x="${cut + 5}" y="11">after ${day(B.checkedTo)}: orders still to be placed can change this</text>`}${hit}</svg>` +
    '<div class="covkey"><span><i class="k-out"></i>go out on the day</span><span><i class="k-wait"></i>wait for a component</span></div>';
}
// the components that hold baskets up, the first one first
function causes(days) {
  const by = new Map();
  for (const d of days) for (const h of d.held) { const c = by.get(h.component) || { id: h.component, from: d.date, baskets: 0, of: new Map() }; c.baskets += h.baskets; c.of.set(h.basket, (c.of.get(h.basket) || 0) + h.baskets); by.set(h.component, c); }
  return [...by.values()].sort((a, b) => a.from.localeCompare(b.from) || b.baskets - a.baskets);
}
const row = c => `<tr><td>${B.short.includes(c.id) ? `<a href="issues.html#issue=short:${esc(c.id)}">${esc(name(c.id))}</a>` : esc(name(c.id))}</td><td class="nw">${day(c.from)}</td><td class="num">${num(c.baskets)}</td><td>${[...c.of].sort((a, b) => b[1] - a[1]).map(([id, n]) => `${esc(name(id))} ${num(n)}`).join(', ')}</td><td>${B.short.includes(c.id) ? 'An issue is open' : c.from > B.checkedTo ? `Raised ${day(addDays(c.from, 1 - B.shortageDays))} if it is still short` : ''}</td></tr>`;
const NO = { plan: 'The demand plan ends too soon', orders: 'Far fewer store orders than usual have been received', record: 'A record cannot be read' };
function body() {
  const o = B[view]; if (!o) return '<p>IRIS has not worked this out yet.</p>';
  const days = o.days, first = days.find(waits), shown = on ? days.filter(d => d.date === on) : days, list = causes(shown), end = days.at(-1).date, stop = Object.entries(o.stopped);
  const lead = !first ? `Every basket wanted up to ${day(end)} can go out on its day.` : first === days[0] ? `${num(waits(first))} of today's ${num(first.wanted)} baskets have to wait.` : `Every basket wanted before ${day(first.date)} can go out on its day.`;
  const near = days.filter(d => d.date <= B.checkedTo);
  return `<h2 class="ph">${lead}</h2><p>${num(sum(near.map(d => d.out)))} of ${num(sum(near.map(d => d.wanted)))} baskets wanted by ${day(B.checkedTo)} go out on their day, from stock, goods on the way and open orders. Deliveries are counted on the day suppliers usually deliver. Issues use the dates asked for, so their days can differ.</p>` +
    (stop.length ? `<p>No order is offered for cancelling for ${stop.length} ${plural(stop.length, 'component', 'components')}. ${esc([...new Set(stop.map(s => NO[s[1]]))].join('. '))}.</p>` : '') + bars(days) +
    `<h3>What they are waiting for${on ? ` on ${day(on)}` : ''}</h3>` + (list.length ? `<table id="causes"><thead><tr><th>Component</th><th>First day</th><th class="num">Baskets that wait</th><th>Which baskets</th><th></th></tr></thead><tbody>${list.map(row).join('')}</tbody></table>` : '<p>Nothing.</p>') +
    (!on && o.onTimeKept > o.onTime ? `<p>If baskets are packed in the order they are wanted, ${num(o.onTime)} of ${num(o.wanted)} baskets go out on their day by ${day(end)}. If scarce components are kept for the baskets that earn the most from them, ${num(o.onTimeKept)} do.</p>` : '');
}
function render() {
  const old = document.querySelector('.bk')?.scrollTop || 0;
  document.getElementById('page').innerHTML = header('baskets', B) + `<div class="counts" role="group" aria-label="Demand">${VIEWS.map(([id, text]) => `<button class="cnt" type="button" data-view="${id}" aria-pressed="${view === id}">${text}</button>`).join('')}</div><div class="main solo"><div class="panel bk" tabindex="-1">${body()}</div></div>`;
  document.querySelector('.bk').scrollTop = old;
}
screen({ read: () => api('baskets'), draw(data) { B = data; render(); } });
const page = document.getElementById('page'), pick = e => { const v = e.target.closest('[data-view]'), d = e.target.closest('[data-day]'); if (!v && !d) return; if (v) { view = v.dataset.view; on = ''; } else on = on === d.dataset.day ? '' : d.dataset.day; render(); document.querySelector(v ? `[data-view=${view}]` : `[data-day="${d.dataset.day}"]`)?.focus({ preventScroll: true }); };
page.addEventListener('click', pick);
page.addEventListener('keydown', e => { if ((e.key === 'Enter' || e.key === ' ') && e.target.matches('[data-day]')) { e.preventDefault(); pick(e); } });
