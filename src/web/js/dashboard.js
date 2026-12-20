// The Dashboard: one screen, no actions. Each row opens with the issues of its area; a figure links to its issue.
import { esc, num, day, dayMonth, weekday, thousands, pct1, part, brief, plural, sum, usd, api, screen, header } from './common.js';
import { buildProblems, problemsOf, isOpen } from './problems.js';

const ICON = {
  gauge: ['5 0 42 34', '<path d="M8 28a18 18 0 0136 0"/><path d="M26 28l9-11"/><circle cx="26" cy="28" r="2.5" style="fill:var(--card)"/><path d="M8 28h4M40 28h4M26 10v4"/>'],
  pick: ['5 0 40 34', '<path d="M6 16h24v16H6z"/><path d="M6 16l4-6h16l4 6"/><path d="M38 4v14M33 9l5-5 5 5"/>'],
  store: ['3 0 46 34', '<path d="M6 14v18h40V14"/><path d="M4 14l4-10h36l4 10z"/><path d="M20 32V22h12v10"/>'],
  clip: ['14 0 24 34', '<rect x="15" y="3" width="22" height="29" rx="1.5"/><rect x="21" y="1" width="10" height="5" rx="1" style="fill:var(--card)"/><path d="M19.5 13h13M19.5 19h13M19.5 25h8"/>'],
  van: ['5 0 42 34', '<path d="M6 6h26v18H6z"/><path d="M32 11h8l6 7v6H32z"/><circle cx="14" cy="27" r="4" style="fill:var(--card)"/><circle cx="39" cy="27" r="4" style="fill:var(--card)"/>'],
  dock: ['3 0 46 34', '<path d="M4 14L26 4l22 10v18H4z"/><path d="M14 32V20h24v12M14 25h24"/>'],
  boxes: ['3 0 46 34', '<path d="M5 18h18v14H5zM27 18h18v14H27zM16 4h18v14H16z"/><path d="M14 18v5M36 18v5M25 4v5"/>'],
  clock: ['5 0 34 34', '<circle cx="22" cy="18" r="14"/><path d="M22 9v9l6 4"/>'],
  drop: ['7 0 30 34', '<path d="M22 3C16 12 10 18 10 23a12 12 0 0024 0c0-5-6-11-12-20z"/>'],
  gift: ['5 0 42 34', '<path d="M8 14h36v6H8zM11 20h30v12H11zM26 14v18"/><path d="M26 14c-4-8-12-8-10-3s10 3 10 3zM26 14c4-8 12-8 10-3s-10 3-10 3z"/>'],
  tick: ['14 0 24 34', '<rect x="15" y="3" width="22" height="29" rx="1.5"/><rect x="21" y="1" width="10" height="5" rx="1" style="fill:var(--card)"/><path d="M20 19l4 4 8-9"/>'],
  cal: ['9 0 34 34', '<rect x="10" y="6" width="32" height="26"/><path d="M10 13h32M18 3v6M34 3v6"/><path d="M16 20h4M24 20h4M32 20h4M16 26h4M24 26h4"/>'],
  road: ['3 0 38 34', '<path d="M4 6h22v16H4z"/><path d="M26 10h8l5 6v6H26z"/><circle cx="11" cy="25" r="3.5" style="fill:var(--card)"/><circle cx="33" cy="25" r="3.5" style="fill:var(--card)"/>'],
  tag: ['10 0 24 34', '<path d="M28 10c-1.5-3-4-4-7-4-4 0-7 2-7 5.5 0 8 14 4 14 12 0 3.5-3 5.5-7 5.5-3.5 0-6-1.5-7.5-4.5M21 2v30"/>'],
};
const icon = n => `<svg viewBox="${ICON[n][0]}" preserveAspectRatio="xMinYMid meet" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" stroke-linecap="round">${ICON[n][1]}</svg>`;
const link = issue => `issues.html#issue=${encodeURIComponent(issue)}`;
// a figure of an area card: a link when its problem is open on Issues
const figure = (n, text, { href = null } = {}) => href ? `<a class="act" href="${href}"><span class="n">${num(n)}</span> ${text}</a>` : `<div class="fig"><span class="n">${num(n)}</span> ${text}</div>`;
const label = (date, i) => i === 0 ? 'Today' : weekday(date);
// a long name may break between its syllables under a narrow column
const hyphenate = w => esc(w).replace(/(nut|bread|mint|late|side|derland)/i, (m, x, at) => at ? '\u00ad' + m : m);

function areas(d, problems) {
  const find = id => problems.find(p => p.id === id), to = id => { const p = find(id); return p && isOpen(p) ? link(p.id) : null; };
  const { short, over, humidity: hum, toPack: pack, stock, revenue: rev } = d, plan = short.find(s => s.basis === 'plan'), dock = hum.days[0], tolerance = d.toleranceDays;
  const above = hum.days.filter(x => Math.max(x.forecast || 0, x.measured || 0) > hum.limit), stores = d.lateOrders.stores.slice(0, 5), more = d.lateOrders.stores.slice(5);
  return [
    { name: 'INBOUND', cards: [
      { icon: 'clip', title: 'On order, not shipped', n: num(d.onOrder.units), unit: 'units', sub: `${num(d.onOrder.pastFirst)} lines past ship date`, foot: `${d.onOrder.lateForShort} for a short component`,
        over: figure(d.onOrder.late, `${plural(d.onOrder.late, 'line', 'lines')} more than ${tolerance} days late`, { href: to('lines') }) },
      { icon: 'van', title: 'In transit', n: num(d.inTransit.units), unit: 'units', sub: `on ${num(d.inTransit.shipments)} shipments`, over: figure(d.inTransit.pastPromise, 'past the promised date', { href: to('inbound') }), foot: `${d.inTransit.pastExpected} past expected arrival · ${d.inTransit.pastLimit} over ${tolerance} days` },
      { icon: 'dock', title: `To unload, next ${d.arriving.length} days`, chart: { ca: 'var(--green)', key: [['a', 'on the way'], ['w', 'late, likely day']], cols: d.arriving.map((x, i) => ({ lab: label(x.date, i), a: x.transit, b: 0, o: x.late, val: thousands(x.transit + x.late), hi: i === 0 })) } },
      { icon: 'gauge', title: 'Supplier on-time', bars: { ca: 'var(--green)', cb: 'var(--warn)', max: 100, head: ['', 'on time, to date', '', 'overdue now'], rows: d.suppliers.map(s => ({ lab: esc(brief(s.name)), a: s.percent, b: 100 - s.percent, val: Math.round(s.percent) + '%', x: num(s.pastExpected) })) } } ] },
    { name: 'INVENTORY', cards: [
      { icon: 'boxes', title: 'On hand, shippable', n: num(stock.canShip), unit: 'units', sub: `expires on or after ${dayMonth(stock.shipFrom)}`, foot: 'cover for orders and the plan',
        over: `<div class="cov2"><a class="act" href="${short.length ? link('short:' + short[0].component) : 'issues.html'}"><span class="n">${short.length}</span> short</a><span class="dot"> · </span><a class="act" href="${over.length ? link('over:' + over[0]) : 'issues.html'}"><span class="n">${over.length}</span> over</a></div>` },
      { icon: 'clock', title: 'Short-dated', n: pct1(stock.shortDated / stock.total * 100), unit: 'short-dated', sub: `${num(stock.shortDated)} expire before ${dayMonth(stock.shipFrom)}`, foot: `To ship this week: ${stock.leavingLots} ${plural(stock.leavingLots, 'lot', 'lots')}, ${num(stock.leavingUnits)} units`,
        over: figure(stock.expiredLots, `${plural(stock.expiredLots, 'lot', 'lots')} expired`, { href: to('expired') }) },
      { icon: 'drop', title: 'Humidity', alert: `<a class="act alert-n${above.length ? '' : ' ink'}" href="${to('humidity') || 'issues.html'}"><span class="n">${above.length}</span> ${plural(above.length, 'day', 'days')} forecast above ${hum.limit}%</a>`,
        chart: { ca: 'var(--warn)', cb: 'var(--green)', key: [], max: 120, flip: true, note: `<span class="m${dock.measured > hum.limit ? ' red' : ''}">${dock.at ? `dock ${dock.at}: ${dock.latest}%` : 'no dock reading yet today'}</span><span>forecast</span>`,
          cols: hum.days.map((x, i) => { const v = x.forecast || 0, high = v > hum.limit; return { lab: label(x.date, i), a: high ? v : 0, b: high ? 0 : v, val: v ? v + '%' : '', hi: i === 0 }; }) } },
      { icon: 'pick', title: 'Next lot to pick', list: { head: ['component', 'ship by', 'units'], rows: d.nextLots.map(l => [esc(part(l.name)), day(l.shipBy), num(l.units)]), foot: `Earliest expiration first. Over ${d.shelfDays} days left at shipment` } } ] },
    { name: 'PACKING', cards: [
      { icon: 'gift', title: 'To pack', n: num(pack.baskets), unit: 'baskets', sub: `${num(pack.dueSoon)} due by ${dayMonth(pack.dueBy)}`, over: figure(pack.lateLines, `${plural(pack.lateLines, 'line', 'lines')} late to pack`, { href: to('packing') }), foot: `${num(pack.late)} past committed ship date` },
      { icon: 'tick', title: 'Ready to pack', n: num(pack.ready), unit: `of ${num(pack.dueSoon)} baskets`, sub: pack.delivered ? `${num(pack.delivered)} more wait for deliveries` : '', over: pack.short ? figure(pack.short, `short of ${esc(pack.shortOf.map(part).join(', '))}`, { href: to('short:' + (short.find(x => pack.shortOf.includes(x.name))?.component || '')) }) : '', foot: plan ? `${esc(part(plan.name))}: ${num(plan.baskets)} baskets short` : `No shortage within ${d.shortageDays} days` },
      { icon: 'cal', title: `Packing plan, next ${d.packingPlan.length} days`, wide: true, chart: { ca: 'var(--green)', key: [['a', 'ready to pack'], ...(short.length ? [['w', 'short']] : [])], every: 2, room: short.length ? 1.7 : 1.32,
        cols: d.packingPlan.map((x, i) => { const o = sum(short.filter(s => s.date === x.date).map(s => s.baskets)); return { lab: String(+x.date.slice(8)), a: x.baskets, b: 0, o, val: num(x.baskets), hi: i === 0, top: o ? `<span class="sl">${num(o)} short</span>` : '' }; }) } } ] },
    { name: 'OUTBOUND', row: 'r5', cards: [
      { icon: 'road', title: 'Outbound in transit', n: num(d.outbound.units), unit: 'baskets', sub: `on ${num(d.outbound.shipments)} shipments`, over: figure(d.outbound.pastLimit, `more than ${tolerance} days late`, { href: to('store') }), foot: `${num(d.outbound.pastPromise)} shipments past the promised arrival` },
      { icon: 'store', title: 'Orders past ship date', bars: { ca: 'var(--warn)', cb: 'var(--warnsoft)', max: Math.max(1, ...stores.map(x => x.late)), big: `<span class="n">${num(d.lateOrders.total)}</span> orders`, rep: `${num(d.lateOrders.overdue)} overdue`,
        rows: stores.map(x => ({ lab: esc(brief(x.name)), a: x.overdue, b: x.late - x.overdue, val: num(x.late) })), more: more.length ? `${more.length} more ${plural(more.length, 'store', 'stores')} · ${sum(more.map(x => x.late))} orders` : '' } },
      { icon: 'gauge', title: 'Shipped first time', n: pct1(d.firstTime.percent), unit: 'of order lines', sub: 'on closed orders', over: figure(d.firstTime.second, 'shipped twice'), foot: `of ${num(d.firstTime.lines)} order lines` },
      { icon: 'tag', title: 'Revenue', chart: { ca: 'var(--green)', key: [['a', `shipped $${thousands(sum(rev.map(r => r.shipped)))}`], ['b', `to ship $${thousands(sum(rev.map(r => r.toShip)))}`]], names: true, cols: rev.map(r => ({ lab: hyphenate(r.name.split(' ')[0]), a: r.shipped, b: r.toShip, val: thousands(r.shipped) })) } } ] },
  ];
}

function countBody(c) {
  return `<div class="body"><div><span class="n">${c.n}</span> ${c.unit}</div><div class="sm">${c.sub || ''}</div>${c.over || '<div></div>'}<div class="sm">${c.foot}</div></div>`;
}
function chartBody(ch) {
  const total = ch.cols.map(x => x.a + x.b + (x.o || 0)), max = ch.max || Math.max(1, ...total) * (ch.room || 1.18), top = total.indexOf(Math.max(...total)), grid = `grid-template-columns:repeat(${ch.cols.length},1fr)`, bar = (cls, v) => `<i class="${cls}" style="height:${v / max * 100}%"></i>`;
  const cols = ch.cols.map((x, i) => `<div class="col${x.top ? ' sr' : ''}"><span class="v" style="bottom:calc(${total[i] / max * 100}% + 3px)">${x.top || ''}${!ch.every || i % ch.every === 0 || i === top || x.top ? x.val : ''}</span>${x.o ? bar('w', x.o) : ''}${ch.flip ? bar('a', x.a) + bar('b', x.b) : bar('b', x.b) + bar('a', x.a)}</div>`).join('');
  const labels = ch.cols.map((x, i) => `<span class="${!ch.names && (i === 0 || i === top) ? 'hi' : ''}">${x.lab}</span>`).join('');
  return `<div class="plot">${ch.note ? `<div class="pnote">${ch.note}</div>` : ''}<div class="chart${ch.names ? ' names' : ''}" style="${grid}">${cols}</div><div class="labs${ch.names ? ' names' : ''}" style="${grid}">${labels}</div></div>`;
}
function barsBody(h) {
  const row = r => `<div class="hr${r.x != null ? ' x' : ''}"><span class="hl">${r.lab}</span><span class="ht"><i class="a" style="width:${r.a / h.max * 100}%"></i><i class="b" style="width:${r.b / h.max * 100}%"></i></span><span class="hv">${r.val}</span>${r.x != null ? `<span class="hx">${r.x}</span>` : ''}</div>`;
  return `<div class="hb">${h.big ? `<div class="big"><span>${h.big}</span><span class="rep">${h.rep}</span></div>` : ''}${h.head ? `<div class="hr h x">${h.head.map(t => `<span>${t}</span>`).join('')}</div>` : ''}${h.rows.map(row).join('')}${h.more ? `<div class="more">${h.more}</div>` : ''}</div>`;
}
function listBody(t) {
  const row = (x, cls) => `<div class="lr ${cls}">${x.map(y => `<span>${y}</span>`).join('')}</div>`;
  return `<div class="ls">${row(t.head, 'h')}${t.rows.map(x => row(x, '')).join('')}<div class="foot">${t.foot}</div></div>`;
}
function card(c) {
  const g = c.chart || c.bars, key = g?.key && !c.alert ? `<div class="key">${g.key.map(([s, t]) => `<span><i class="${s}"></i>${t}</span>`).join('')}</div>` : '';
  return `<section class="card" style="${c.wide ? 'grid-column:span 2;' : ''}${g?.ca ? `--ca:${g.ca};` : ''}${g?.cb ? `--cb:${g.cb};` : ''}"><div class="top">${icon(c.icon)}<h2>${c.title}</h2>${key}${c.alert || ''}</div>${c.chart ? chartBody(c.chart) : c.bars ? barsBody(c.bars) : c.list ? listBody(c.list) : countBody(c)}</section>`;
}

// ---- the issues of each area, the first card of its row. Red is an overdue issue, and nothing else on this screen
const AREA = { lines:'INBOUND', inbound:'INBOUND', dock:'INBOUND', expired:'INVENTORY', week:'INVENTORY', humidity:'INVENTORY', over:'INVENTORY', short:'PACKING', packing:'PACKING', store:'OUTBOUND' };
const WARN = '<svg viewBox="4 0 38 34" preserveAspectRatio="xMinYMid meet" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"><path d="M22 3 39 32H5Z"/><path d="M22 13v9"/><path d="M22 27v.2" stroke-width="3"/></svg>';
const SHORTER = { week:'Turning short-dated', packing:'Orders overdue to pack', humidity:'Humidity above limit' };
function issues(area, jobs) {
  const mine = jobs.filter(p => AREA[p.kind.id] === area), over = mine.filter(p => p.kind.id === 'over'), rows = [];
  for (const p of mine) {
    if (p.kind.id === 'over') { if (p === over[0]) rows.push({ p, name: over.length > 1 ? 'Over-ordered (' + over.length + ')' : p.name, n: sum(over.map(x => x.qty[0])), usd: sum(over.map(x => x.money[0])), red: over.some(x => x.urgency === 'Overdue'), decide: over.some(x => x.decisions) }); continue; }
    rows.push({ p, name: p.kind.id === 'short' ? p.name.replace('Component shortage: ', 'Short: ') : SHORTER[p.kind.id] || p.name, n: p.qty[0], usd: p.money?.[0], red: p.urgency === 'Overdue', decide: p.decisions > 0 });
  }
  const count = mine.filter(p => p.decisions > 0).length, of = u => mine.filter(p => p.urgency === u).length, due = [[of('Overdue'), 'overdue'], [of('Today'), 'today']].filter(x => x[0]).map(x => x.join(' ')).join(' · ');
  const line = r => `<a class="ir${r.red ? ' red' : ''}${r.decide ? '' : ' calm'}" href="${link(r.p.id)}"><span>${esc(r.name)}</span><span class="q"><i>${num(r.n)}</i> ${esc(r.p.qty[1])}</span><span class="q m"${r.usd == null ? '' : ` title="${esc(r.p.money[1])}"`}>${r.usd == null ? '' : `<i>${usd(Math.round(r.usd))}</i>`}</span></a>`;
  const calm = rows.filter(r => !r.decide);
  return `<section class="card iss"><div class="ih">${WARN}<span class="n">${count}</span><span class="td">to decide</span>${due ? `<span class="late">${due}</span>` : ''}</div><div class="il">${rows.filter(r => r.decide).map(line).join('')}${calm.length ? (count ? `<div class="rest">Nothing to decide</div>` : '') + calm.map(line).join('') : ''}</div></section>`;
}

screen({
  every: 60,
  read: async () => { const [d, t] = await Promise.all([api('dashboard'), api('tasks')]); return { d, t }; },
  draw({ d, t }) {
    const problems = buildProblems(t), jobs = problemsOf(problems, d.roles).filter(isOpen);
    document.getElementById('page').innerHTML = header('dashboard', d) +
      areas(d, problems).map(a => `<section class="area"><header><h1>${a.name}</h1></header><div class="row${a.row ? ' ' + a.row : ''}">${issues(a.name, jobs) + a.cards.map(card).join('')}</div></section>`).join('');
  },
});
