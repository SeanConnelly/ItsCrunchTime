// The Issues screen: the problems of every role the person holds, and the one selected with what IRIS found, the options and the records.
import { esc, num, usd, day, api, screen, header, roleName, plural } from './common.js';
import { buildProblems, problemsOf, isOpen, decisionOf, groupsOf, closedOf, stateText } from './problems.js';
import { coverChart } from './chart.js';

const FILTERS = ['open', 'closed'], wide = () => matchMedia('(min-width: 1025px)').matches;
let F = null, problems = [], filter = 'open', sel = null, rec = null, error = '', sending = false, follow = 0, drawn = null;
const chosen = {}, comment = {}, given = {}, review = {}, aside = {}, opened = {}, accepted = {}, charts = {};
const problem = id => problems.find(p => p.id === id && F.roles.includes(p.role));
const hash = (id, f = filter, r = null) => [id ? 'issue=' + encodeURIComponent(id) : '', r ? 'rec=' + encodeURIComponent(r) : '', 'filter=' + f].filter(Boolean).join('&');
const groups = () => groupsOf(problemsOf(problems, F.roles).filter(p => isOpen(p) || p.id === sel));
function readHash() {
  const h = new URLSearchParams(location.hash.slice(1)); filter = FILTERS.includes(h.get('filter')) ? h.get('filter') : 'open'; sel = problem(h.get('issue')) ? h.get('issue') : null; rec = h.get('rec');
  if (!sel && filter !== 'closed' && wide()) sel = groups()[0]?.list[0].id || null;
}

// ---- the list
function counts() {
  const b = (f, text, n) => `<button class="cnt" type="button" data-filter="${f}" aria-pressed="${filter === f}">${text} <span class="n">${n}</span></button>`;
  return b('open', 'Open', problemsOf(problems, F.roles).filter(isOpen).length) + b('closed', 'Closed', closedOf(F).length);
}
// one line for each issue: its type in one word, what it is about, how much, what it is worth, and the day that matters in its group
const row = p => `<a class="it${p.red ? ' red' : ''}${p.state.k === 'awaiting' || p.state.k === 'failed' ? '' : ' calm'}" href="#${hash(p.id)}" data-id="${esc(p.id)}" aria-label="${esc(`${p.name}, ${num(p.qty[0])} ${p.qty[1]}, ${p.money ? `${usd(Math.round(p.money[0]))} ${p.money[1]}, ` : ''}${stateText(p.state)}${p.urgency ? ', ' + p.urgency.toLowerCase() : ''}`)}"${sel === p.id ? ' aria-current="true"' : ''}>` +
  `<span class="ty">${esc(p.kind.word)}</span><span class="wh">${esc(p.label)}</span><span class="q"><i>${num(p.qty[0])}</i> ${esc(p.qty[1])}</span><span class="mo">${p.money ? `<i>${usd(Math.round(p.money[0]))}</i> <small>${esc(p.money[1])}</small>` : ''}</span><span class="du">${esc(p.state.k === 'awaiting' ? (p.urgency === 'Today' ? '' : day(p.due)) : p.state.until ? day(p.state.until) : stateText(p.state))}</span></a>`;
function list() {
  if (filter === 'closed') return `<div role="list" aria-label="Closed">` +
    (closedOf(F).map(x => `<div class="cl" role="listitem"><span>${day(x.at)} ${x.at.slice(11)}</span><span class="ty">${esc(x.word)}</span><span>${esc(x.problem)}<br>${esc(x.what)}</span><span>${esc(x.how)}</span></div>`).join('') || '<div class="none">Nothing has been closed.</div>') + '</div>';
  return groups().map(g => `<div class="gr"><span>${g.name}</span><span>${g.dates}</span></div>${g.list.map(row).join('')}`).join('') || '<div class="none">Nothing is open.</div>';
}

// ---- the selected issue: what it is, the decision, then why
const checks = list => `<table class="chk"><tbody>${list.map(([at, text]) => `<tr><td>${esc(at)}</td><td>${esc(text)}</td></tr>`).join('')}</tbody></table>`;
const more = (p, key, title, body, open = false) => `<details data-key="${esc(p.id)}|${key}"${opened[`${p.id}|${key}`] ?? open ? ' open' : ''}><summary>${esc(title)}</summary>${body}</details>`;
function panel() {
  const p = problem(sel); if (!p || filter === 'closed') return '';
  const d = decisionOf(p, rec), t = p.tally;
  let h = `<div class="pscroll" id="ptop" data-id="${esc(p.id)}" tabindex="-1" role="region" aria-label="Selected issue"><section class="what"><p class="kick"><span class="ty">${esc(p.kind.word)}</span> ${esc(p.label)}<span class="role">${esc(roleName(p.role))}${p.state.k === 'awaiting' ? '' : ` · ${esc(stateText(p.state))}`}</span></p><h2 class="ph">${esc(p.what)}</h2>${p.brief ? `<p class="lead">${esc(p.brief)}</p>` : ''}</section>`;
  if (d) h += decision(p, d);
  if (p.component) h += `<section class="why"><h3>Stock that can ship</h3><div id="chart" data-component="${esc(p.component)}">${charts[p.component] || ''}</div></section>`;
  h += `<section class="why"><h3>What IRIS did</h3>${p.did ? `<p class="did" id="summary">${esc(p.did)}</p>` : ''}` +
    (t?.rows.length ? `<table class="car" id="tally"><thead><tr><th>Carrier</th>${t.cols.map(c => `<th>${esc(c)}</th>`).join('')}</tr></thead><tbody>${t.rows.map(([c, ...n]) => `<tr><td>${esc(c)}</td>${n.map(x => `<td>${x ? num(x) : ''}</td>`).join('')}</tr>`).join('')}</tbody></table>` : '') +
    (p.steps.length ? more(p, 'steps', 'Each step', checks(p.steps)) : '') + records(p, d) + '</section></div>';
  return h + (d?.options && !accepted[d.id] ? actions(d) : '');
}
// the heading of the decision says when it is needed
const when = p => p.urgency === 'Today' ? 'Decide today' : p.urgency && p.urgency !== 'Overdue' ? `Decide by ${day(p.due)}` : 'Decide';
function decision(p, d) {
  const it = d.item, k = p.kind, done = accepted[d.id]; let h = '';
  // one record of several: the others that wait are beside it
  if (it && k.tab) { const all = p.waiting.includes(it) ? p.waiting : [it, ...p.waiting];
    h += `<div class="seg" role="group" aria-label="${esc(k.many)} to decide">${all.map(x => { const [a, b] = k.tab(x.i.record); return `<button type="button" data-rec="${esc(x.i.uid)}" aria-pressed="${x === it}"><span>${esc(a)}</span><small>${esc(b)}</small></button>`; }).join('')}</div><p class="about">${esc(k.about(it.i))}</p>`; }
  if (done) h += `<div class="sent" id="sent"><p>Accepted ${esc(done.at)}: ${esc(done.name.replace(/\.$/, ''))}.</p><p class="w">IRIS is carrying it out.</p></div>`;
  else if (d.options) h += options(d);
  else if (it?.i.note && it.i.finding.answer) h += `<div class="sent" id="sent"><p>${esc(it.i.finding.answer)}</p><p class="w">Comment: ${esc(it.i.note)}</p><p class="w">${esc(stateText(it.s, F.roles))}.</p></div>`;
  else if (it && k.tab) h += `<div class="sent"><p>${esc(it.i.finding.answer || '')}</p><p class="w">${esc(stateText(it.s, F.roles))}.</p></div>`;
  return h && `<section class="decide"><h3>${d.options && !done ? when(p) : 'Decision'}</h3>${h}</section>`;
}
function options(d) {
  const cost = d.options.some(o => o.saved !== undefined); // only a component over has it: what each option leaves unspent
  const pick = chosenOption(d), covers = d.short && d.options.every(o => !o.shortAfter), same = d.options.length > 1 && d.options.every(o => o.downside === d.options[0].downside) ? d.options[0].downside : '';
  const card = o => { const down = same ? '' : (o.downside || '').replace(/^None\. /, ''), why = o.recommended && o.why && !down.includes(o.why) ? (covers ? o.why.replace(/^It covers the shortage and /, 'It ') : o.why) : '';
    return `<label class="op"><input type="radio" name="o" value="${esc(o.id)}"${pick === o ? ' checked' : ''}><span class="on">${esc(o.name)}${o.recommended ? '<em>Recommended</em>' : ''}${cost ? `<b class="usd">${usd(o.saved)}</b>` : ''}</span><span class="do">${esc([(o.does || '').replace(/^Asks .* to arrive by (.+? instead of .+)$/, 'Arrives by $1'), d.short && !covers ? `${num(o.shortAfter)} ${plural(o.shortAfter, 'basket', 'baskets')} still short.` : '', why].filter(Boolean).join(' '))}</span>${o.warning ? `<span class="wn">${esc(o.warning)}</span>` : ''}${down ? `<span class="dn">${esc(down)}</span>` : ''}</label>`; };
  const all = [covers ? `${d.options.length > 1 ? 'Each one' : 'It'} covers the shortage.` : '', same].filter(Boolean).join(' ');
  return `<form class="opts" id="dec" novalidate>${cost ? '<p class="uh">Spending avoided</p>' : ''}${d.options.map(card).join('')}</form>${all ? `<p class="all">${esc(all)}</p>` : ''}`;
}
// always in view: the comment, put aside, accept
function actions(d) {
  const pick = chosenOption(d), dated = pick && needsDate(d, pick), ready = pick && (!dated || given[d.id]) && !sending;
  return `<form class="act2" id="track" novalidate>${error ? `<span class="err" role="alert" id="err">${esc(error)}</span>` : ''}${dated ? `<label class="own">Ship date given by the supplier<input type="date" name="given" min="${F.asOf}" value="${esc(given[d.id] || '')}"></label>` : ''}` +
    `<input type="text" name="comment" maxlength="400" autocomplete="off" aria-label="Comment" placeholder="Comment${pick && !pick.recommended && d.options.some(o => o.recommended) ? '' : ', optional'}" value="${esc(comment[d.id] || '')}">` +
    (aside[d.id] ? `<label>until<input type="date" name="review" aria-label="Put aside until" min="${F.asOf}" value="${esc(review[d.id] || '')}"></label>` : '') +
    `<button class="btn quiet" type="button" id="aside"${sending ? ' disabled' : ''}>Put aside</button><button class="btn pri" type="button" id="accept"${ready ? '' : ' disabled'}>Accept</button></form>`;
}
// the recommended option is chosen until the person chooses another
const chosenOption = d => d.options.find(o => o.id === chosen[d.id]) || d.options.find(o => o.recommended) || (d.options.length === 1 ? d.options[0] : null);
const needsDate = (d, o) => d.askDate && !!o.input;
const ORDER = { awaiting: 0, failed: 0, notchecked: 1, checking: 2, waiting: 3, closed: 4 };
function records(p, d) {
  const k = p.kind, rows = k.rows ? k.rows(p.items[0].i, F) : p.items.map((x, n) => ({ x, n, cells: k.cells(x.i.record, x.i), apart: k.apart?.(x.i.record) })).sort((a, b) => ORDER[a.x.s.k] - ORDER[b.x.s.k] || (k.sortBy ? k.sortBy(a.x.i.record).localeCompare(k.sortBy(b.x.i.record)) : 0) || a.n - b.n), span = k.cols.length + (k.noState ? 0 : 1);
  if (!rows.length) return '';
  const pickable = !k.single && !k.together;
  const tr = r => `<tr${r.x ? ` data-rec="${esc(r.x.i.uid)}"` : ''}${pickable ? ` class="pick" tabindex="0" aria-selected="${d?.item === r.x}"` : ''}>${r.cells.map((c, n) => `<td class="${k.cols[n][1] ? 'num' : /^(Mon|Tue|Wed|Thu|Fri|Sat|Sun) \d+ \w{3}$/.test(c) ? 'nw' : /answer|Reply/.test(k.cols[n][0]) ? 'ans' : ''}">${c}</td>`).join('')}${k.noState ? '' : `<td class="st">${esc(stateText(r.x.s, F.roles)).replace(/(\w{3}) (\d+) (\w{3})$/, '$1&nbsp;$2&nbsp;$3')}</td>`}</tr>`;
  const main = rows.filter(r => !r.apart), apart = rows.filter(r => r.apart), said = [p.chain, p.note, k.chart ? p.counted : ''].filter(Boolean).join(' ');
  return more(p, 'records', rows.length === 1 ? `The ${k.one}` : `All ${rows.length} ${k.many}`, `${said ? `<p class="said">${esc(said)}</p>` : ''}<table class="recs"><thead><tr>${k.cols.map(([t, n]) => `<th class="${n ? 'num' : ''}">${esc(t)}</th>`).join('')}${k.noState ? '' : '<th>State</th>'}</tr></thead><tbody>${main.map(tr).join('')}` +
    (apart.length ? `<tr class="gh"><td colspan="${span}">${esc(k.apartTitle)}</td></tr>${apart.map(tr).join('')}` : '') + '</tbody></table>' + (k.chart ? `<p class="said">The chart: each day's demand is the larger of the store orders due and the plan. Store orders past their ship date count today. Deliveries due today or earlier count from tomorrow.</p>` : ''), k.open || !k.chart && !d?.options);
}

// ---- draw
function render(focus) {
  const p = panel(), old = document.getElementById('ptop'), top = old?.dataset.id === sel && drawn === rec ? old.scrollTop : 0, listTop = document.querySelector('.list')?.scrollTop || 0, page = document.getElementById('page');
  const unchecked = problems.filter(x => F.roles.includes(x.role)).flatMap(x => x.items).filter(x => x.s.k === 'notchecked').length, out = F.systems.length ? `<p class="outage" id="outage">${F.systems.map(s => `${esc(s.system)} has not answered since ${esc(s.since)}.`).join(' ')} ${unchecked ? `${unchecked} ${plural(unchecked, 'item is', 'items are')} waiting for it. ` : ''}IRIS tries again by itself.</p>` : '';
  page.classList.toggle('out', !!out);
  page.innerHTML = header('issues', F) + `<div class="counts" role="group" aria-label="Which issues">${counts()}</div>${out}<div class="main issues${p ? '' : ' solo'}"><div class="list">${list()}</div>${p ? `<div class="panel">${p}</div>` : ''}</div>`;
  drawn = rec; const now = document.getElementById('ptop'); if (now) now.scrollTop = top; document.querySelector('.list').scrollTop = listTop;
  if (focus) document.querySelector(focus)?.focus({ preventScroll: true });
  drawChart();
}
async function drawChart() {
  const box = document.getElementById('chart'); if (!box || charts[box.dataset.component]) return; const c = box.dataset.component;
  try { charts[c] = coverChart(await api('cover/' + encodeURIComponent(c))); } catch (e) { charts[c] = ''; }
  const now = document.getElementById('chart'); if (now?.dataset.component === c) now.innerHTML = charts[c];
}
const refresh = screen({ read: () => api('tasks'), every: () => follow > 0 ? 4 : 30,
  draw(data) { F = data; problems = buildProblems(F); for (const c in charts) delete charts[c];
    const held = sel, ids = new Set(F.issues.filter(i => i.status === 'workflow' && i.role).map(i => i.uid));
    // a decision that has been taken up is shown from what IRIS found
    for (const id of Object.keys(accepted)) if (!accepted[id].issues.some(u => ids.has(u) && !accepted[id].sent.has(u))) if (!accepted[id].issues.some(u => F.issues.find(i => i.uid === u && i.status !== 'closed' && i.finding.outcome === 'decide'))) delete accepted[id];
    follow = Object.keys(accepted).length || problems.some(p => p.items.some(x => x.s.k === 'checking')) ? 1 : 0;
    if (held && problem(held)) { const h = new URLSearchParams(location.hash.slice(1)); filter = FILTERS.includes(h.get('filter')) ? h.get('filter') : filter; } else readHash();
    render(); } });

// ---- what a person does
async function send(call) { sending = true; error = ''; render();
  try { await call(); return true; } catch (e) { error = e.message; return false; } finally { sending = false; } }
async function accept() {
  const p = problem(sel), d = decisionOf(p, rec), o = chosenOption(d); if (!o || sending) return;
  const said = (comment[d.id] || '').trim(), date = needsDate(d, o) ? given[d.id] : '';
  if (d.options.some(x => x.recommended) && !o.recommended && !said) { error = 'A comment is needed when the chosen option is not the recommended one.'; render('#track [name=comment]'); return; }
  accepted[d.id] = { name: o.name, at: F.readAt, issues: d.issues, sent: new Set() };
  const ok = await send(async () => { await api('decisions', 'POST', d.issues.map(uid => ({ issue: uid, selectedOption: String(o.numbers[uid]), comment: [date, said].filter(Boolean).join(' ') }))); for (const uid of d.issues) accepted[d.id].sent.add(uid); });
  if (!ok) delete accepted[d.id]; else { delete comment[d.id]; delete given[d.id]; delete chosen[d.id]; if (d.item) { rec = d.item.i.uid; history.replaceState(null, '', '#' + hash(sel, filter, rec)); } }
  render('#ptop'); follow = 1; setTimeout(() => refresh(true), 1500);
}
const page = document.getElementById('page');
page.addEventListener('click', e => {
  const b = e.target.closest('.cnt[data-filter]'); if (b) { sel = rec = null; location.hash = hash(null, b.dataset.filter); return; }
  if (e.target.closest('#accept')) { accept(); return; }
  if (e.target.closest('#aside')) { putAside(); return; }
  const tr = e.target.closest('tr.pick, .seg [data-rec]'); if (tr) { location.hash = hash(sel, filter, tr.dataset.rec); return; }
});
page.addEventListener('change', e => { if (e.target.name !== 'o') return; const d = decisionOf(problem(sel), rec); chosen[d.id] = e.target.value; error = ''; render(`.opts input[value="${CSS.escape(e.target.value)}"]`); });
// what the person opened stays open when the figures are read again
page.addEventListener('toggle', e => { if (e.target.dataset?.key) opened[e.target.dataset.key] = e.target.open; }, true);
page.addEventListener('input', e => { const d = sel && decisionOf(problem(sel), rec); if (!d) return;
  if (e.target.name === 'comment') comment[d.id] = e.target.value;
  if (e.target.name === 'review') review[d.id] = e.target.value;
  if (e.target.name === 'given') { given[d.id] = e.target.value; const o = chosenOption(d); document.getElementById('accept').disabled = !(o && (!needsDate(d, o) || e.target.value)); } });
// Put aside: the first press asks for the day, the second sends it; the comment is kept as the reason
page.addEventListener('submit', e => { e.preventDefault(); if (e.target.id === 'track' && aside[decisionOf(problem(sel), rec).id]) putAside(); });
async function putAside() {
  const d = decisionOf(problem(sel), rec), until = review[d.id], reason = (comment[d.id] || '').trim();
  if (!aside[d.id]) { aside[d.id] = true; error = ''; render('#track [name=review]'); return; }
  if (!until || until <= F.asOf) { error = 'Choose a day after today.'; render('#track [name=review]'); return; }
  if (reason.length > 100) { error = 'To put it aside, the comment can be up to 100 characters.'; render('#track [name=comment]'); return; }
  if (await send(async () => { for (const uid of d.issues) await api('putaside', 'POST', { issue: uid, until, reason }); })) { delete review[d.id]; delete comment[d.id]; delete aside[d.id]; }
  render('#ptop'); follow = 1; setTimeout(() => refresh(true), 1500);
}
page.addEventListener('keydown', e => {
  const r = e.target.closest('.it[data-id]'), tr = e.target.closest('tr.pick');
  if (tr && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); tr.click(); return; }
  if (r && (e.key === 'ArrowDown' || e.key === 'ArrowUp')) { e.preventDefault(); const all = [...document.querySelectorAll('.it[data-id]')]; all[all.indexOf(r) + (e.key === 'ArrowDown' ? 1 : -1)]?.focus(); } });
addEventListener('hashchange', () => { if (!F) return;
  error = ''; const at = document.activeElement?.closest('tr.pick, .seg [data-rec], .it[data-id]'); readHash(); render(at?.dataset.rec ? `[data-rec="${CSS.escape(at.dataset.rec)}"]` : sel ? `.it[data-id="${CSS.escape(sel)}"]` : null); });
