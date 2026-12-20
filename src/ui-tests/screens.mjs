// Uses the five screens in a browser as the people in the warehouse would, and checks what they see. It changes data; run it
// on a disposable installation that has just been reset and has settled.
//   HR_URL=http://host:port  HR_USER=..  HR_PASSWORD=..  HR_PLAYWRIGHT=path of the playwright package  node src/ui-tests/screens.mjs [shots folder] [read]
// With read, only the steps that change nothing are run.
import { createRequire } from 'node:module';
const { chromium } = createRequire(import.meta.url)(process.env.HR_PLAYWRIGHT || 'playwright');
const { HR_URL, HR_USER, HR_PASSWORD } = process.env, shots = process.argv[2], readOnly = process.argv[3] === 'read', READS = ['sign in', 'Dashboard', 'the Dashboard and Issues agree', 'the counts add up', 'money, where it can change the decision', 'Baskets', 'IRIS cannot be read'];
const browser = await chromium.launch(), context = await browser.newContext({ viewport: { width: 1440, height: 900 } }), page = await context.newPage(), errors = [];
page.on('pageerror', e => errors.push(e.message));
let failed = 0, n = 0; const ok = (good, what) => { console.log((good ? 'PASS ' : 'FAIL ') + what); if (!good) failed++; };
const text = async s => (await page.locator(s).first().innerText()).replace(/\s+/g, ' ').trim(), shot = async name => { if (shots) await page.screenshot({ path: `${shots}/${String(++n).padStart(2, '0')}-${name}.png` }); };
const open = async (file, ready = '.bar-top') => { await page.goto('about:blank'); await page.goto(`${HR_URL}/crunchco/${file}`); await page.waitForSelector(ready); };
const until = async (what, test, seconds = 90) => { for (const end = Date.now() + seconds * 1000; Date.now() < end; await page.waitForTimeout(1000)) if (await test().catch(() => false)) return ok(true, what); ok(false, what); };
// the rows with something to decide: those outside the group Nothing to decide; and what the carriers' table says of one answer
const toDecideRows = () => page.locator('.it:not(.calm)').count();
const answered = async what => page.locator('#tally').evaluate((t, what) => { const n = [...t.tHead.rows[0].cells].findIndex(c => c.innerText === what); return n < 0 ? 0 : [...t.tBodies[0].rows].reduce((sum, r) => sum + +r.cells[n].innerText, 0); }, what);
// choose an option of the decision shown, and accept it
const decide = async (option, { comment, date } = {}) => {
  await page.locator('.op', { hasText: option }).first().locator('input').check();
  if (date) await page.fill('#track [name=given]', date); if (comment) await page.fill('#track [name=comment]', comment);
  await page.click('#accept');
};
const run = async (name, f) => { if (readOnly && !READS.includes(name)) return; console.log('\n' + name); try { await f(); } catch (e) { ok(false, e.message.split('\n')[0]); await shot('failed'); } };

await run('sign in', async () => {
  await open('index.html', '#signin'); ok(await page.inputValue('[name=user]') === 'superuser' && await page.inputValue('[name=password]') === 'SYS', 'the form is filled in with superuser and SYS'); await page.fill('[name=user]', HR_USER); await page.fill('[name=password]', 'wrong'); await page.click('#signin button');
  await until('a wrong password is refused', async () => /not right/.test(await text('#signin'))); await page.fill('[name=password]', HR_PASSWORD); await page.click('#signin button'); await page.waitForSelector('.bar-top'); ok(true, 'signed in'); });
await run('Dashboard', async () => { await page.waitForTimeout(500); await shot('dashboard');
  ok(await page.evaluate(() => document.body.classList.contains('dark')), 'dark unless the person chose light');
  const areas = await page.locator('section.area').evaluateAll(all => all.map(a => ({ name: a.querySelector('h1').innerText, first: a.querySelector('.card').matches('.iss'), n: +a.querySelector('.iss .n').innerText })));
  ok(areas.length === 4 && areas.every(a => a.first), `each area opens with its issues: ${areas.map(a => `${a.name} ${a.n}`).join(', ')}`);
  // red is an overdue issue, and nothing else
  const red = await page.evaluate(() => { const i = document.createElement('i'); i.style.color = 'var(--red)'; document.body.append(i); const c = getComputedStyle(i).color; i.remove(); return [...document.querySelectorAll('#page *')].filter(e => [...e.childNodes].some(x => x.nodeType === 3 && x.data.trim()) && e.getClientRects().length && getComputedStyle(e).color === c).filter(e => !e.closest('.ir.red')).map(e => e.innerText); });
  ok(!red.length, 'red is only on overdue issues' + (red.length ? ': also ' + red.join(', ') : ''));
  const links = await page.locator('section.area .act[href]').evaluateAll(a => a.map(x => x.getAttribute('href'))); ok(links.length >= 6, `${links.length} figures link to their issue`); ok(await page.locator('#page button:not(.mbtn):not(.mi)').count() === 0, 'no buttons');
  ok(await page.evaluate(() => document.documentElement.scrollHeight <= innerHeight), 'one screen'); await page.locator('a.act', { hasText: 'expired' }).click(); await page.waitForSelector('.ph'); ok(/past expiry/.test(await text('.ph')), 'a figure opens its issue: ' + await text('.ph')); });
// the same figure on the Dashboard and on Issues: each says what is left
await run('the Dashboard and Issues agree', async () => {
  await open('index.html', 'section.area'); const dash = await text('#page'), at = (re, t = dash) => +(t.match(re)?.[1] || '').replace(/,/g, '') || 0;
  const money = async s => (await page.locator(s).allInnerTexts()).reduce((t, x) => t + +x.replace(/[$,]/g, ''), 0), shown = await money('.iss .m i');
  const row = async name => { await open('issues.html', '.list'); await page.waitForTimeout(500); const t = await page.locator('.it[data-id]', { hasText: name }).first().innerText().catch(() => ''); return t.replace(/\s+/g, ' '); };
  // every open issue is one click away, and the counts of the areas are the count of the Issues screen
  const rows = await page.locator('.iss .ir').evaluateAll(all => all.map(a => ({ name: a.firstElementChild.innerText, href: a.getAttribute('href'), red: a.matches('.red') }))), toDecide = (await page.locator('.iss .ih .n').allInnerTexts()).reduce((t, x) => t + +x, 0);
  await open('issues.html', '.list'); await page.waitForTimeout(500); const tab = await toDecideRows(); ok(toDecide === tab, `to decide: Dashboard ${toDecide}, Issues ${tab}`);
  const worth = await money('.it[data-id] .mo i'); ok(shown > 0 && Math.abs(shown - worth) <= 10, `the amounts of the issues: Dashboard $${shown}, Issues $${worth}`);
  for (const r of rows.filter(r => r.red)) { await open(r.href, '.ph'); ok(await page.locator('.it.red[aria-current=true]').count() === 1, `${r.name} opens an overdue issue`); }
  const lines = at(/([\d,]+) lines? more than \d+ days late/), lineRow = await row('Purchase lines, not shipped');
  ok(lines === at(/([\d,]+) lines?/, lineRow), `late purchase lines: Dashboard ${lines}, Issues "${lineRow.slice(0, 60)}"`);
  const inbound = at(/([\d,]+) over \d+ days/), inRow = await row('Inbound shipments'); await page.locator('.it[data-id]', { hasText: 'Inbound shipments' }).first().click(); await page.waitForSelector('.ph');
  await until('the inbound panel', async () => /not received|late/.test(await text('.ph')) && (await text('.kick')).includes('Inbound')); ok(inbound === at(/^([\d,]+) late shipments?/, await text('.ph')), `late inbound shipments: Dashboard ${inbound}, Issues "${await text('.ph')}"`);
  const store = at(/([\d,]+) more than \d+ days late/), storeRow = await row('Store deliveries'); await page.locator('.it[data-id]', { hasText: 'Store deliveries' }).first().click(); await page.waitForSelector('#ptop[data-id=store]');
  ok(store === at(/([\d,]+) shipments? (to stores|(is|are) overdue)/, await text('.ph')), `late store shipments: Dashboard ${store}, Issues "${await text('.ph')}"`);
  const shortOf = dash.match(/([\d,]+) short of ([^\n·]+?) (Dark|No shortage|\d)/);
  if (shortOf) { const card = await row(new RegExp('^Short\\s*' + shortOf[2].trim())); ok(+shortOf[1].replace(/,/g, '') === at(/([\d,]+) baskets/, card), `short baskets: Ready to pack ${shortOf[1]} short of ${shortOf[2].trim()}, Issues "${card.slice(0, 70)}"`); }
  else ok(true, 'no packing line is short');
  // back where the next step starts: the expired lots, opened from their figure
  await open('index.html', 'section.area'); await page.locator('a.act', { hasText: 'expired' }).click(); await page.waitForSelector('.ph'); });
await run('expired lots', async () => { await shot('expired'); await decide('for a count'); ok(/comment is needed/i.test(await text('#err')), 'a comment is needed for an option that is not recommended');
  await decide('count the packaging');
  // every lot is written off, also when the person goes to another page at once
  await page.waitForTimeout(1000); await open('index.html', '.area'); await page.waitForTimeout(15000); await open('issues.html#issue=expired', '#ptop');
  await until('all written off', async () => /Written off|put aside|Every|were past expiry/i.test(await text('#ptop')) && !await page.locator('#track').count() && !/To decide/.test(await page.locator('.recs').innerText()), 120); await shot('written-off'); });
await run('a lost store delivery', async () => { await open('issues.html#issue=store', '#track'); const toDecide = () => answered('cannot account for'), before = await toDecide(); await shot('store'); await decide('Send a replacement');
  await until('sent again', async () => await answered('sent again') === 1);  ok(await toDecide() === before - 1, 'one decision less'); await shot('replaced'); });
await run('put aside', async () => { await open('issues.html#issue=store', '#track'); await page.fill('#track [name=comment]', 'Store closed until Monday'); await page.click('#aside'); await page.fill('#track [name=review]', '2026-12-14'); await page.click('#aside');
  await until('waits until the day', async () => await answered('put aside') === 1 && await answered('cannot account for') === 0); await shot('aside'); });
await run('a shortage', async () => { await open('issues.html#issue=short:PART008', '.cov'); await shot('shortage'); const rec = await page.locator('.op em').count(); ok(rec === 1, `${rec} option is recommended`); ok(await page.locator('.op:has(em) input').isChecked(), 'and chosen already');
  ok(await page.evaluate(() => [...document.querySelectorAll('.op'), document.querySelector('#accept')].every(e => e.getBoundingClientRect().bottom <= innerHeight)), 'every option and Accept can be seen without scrolling');
  await page.locator('summary').first().click(); await page.locator('summary').nth(1).click();
  // each delivery IRIS checked is given in units of this component, as in the table, not the whole shipment
  const said = [...(await text('.chk')).matchAll(/with ([\d,]+) units/g)].map(m => m[1]), table = await page.locator('table.recs tbody td.num').allInnerTexts();
  ok(said.length > 0 && said.every(n => table.includes(n)), `checked units ${said.join(', ')} are in the table`); });
await run('the counts add up', async () => {
  // one list holds the issues of every role, and the tab counts the rows to decide
  await open('issues.html', '.list'); await page.waitForTimeout(500); ok(await page.locator('.mi[data-role]').count() === 0, 'no role to switch to');
  // one word says what type each issue is, and the groups hold every open issue once
  const types = await page.locator('.it .ty').allInnerTexts(), known = ['Late', 'Expired', 'Expiring', 'Unscanned', 'Short', 'Over', 'Humid']; ok(types.length > 0 && types.every(t => known.includes(t)), `types: ${[...new Set(types)].join(', ')}`);
  const open1 = +(await text('[data-filter=open] .n')), dates = await page.locator('.it').count(); ok(open1 === dates, `tab ${open1}, rows ${dates}`); ok(await page.evaluate(() => { const l = document.querySelector('.list'); return l.scrollHeight <= l.clientHeight; }), 'the whole list is in view');
  const roles = new Set(); for (const id of await page.locator('.it').evaluateAll(a => a.map(e => e.dataset.id))) { await page.locator(`.it[data-id="${id}"]`).click(); await page.waitForSelector(`#ptop[data-id="${id}"]`); roles.add((await text('.role')).split(' ·')[0]); }
  ok(['Warehouse manager', 'Buyer', 'Receiving', 'Inventory control'].every(r => roles.has(r)), `issues of every role: ${[...roles].join(', ')}`);
  // what each carrier said accounts for every shipment it was asked about
  for (const id of ['store', 'inbound']) { await open('issues.html#issue=' + id, '#tally'); for (const r of await page.locator('#tally tbody tr').evaluateAll(a => a.map(r => [...r.cells].map(c => c.innerText)))) ok(+r[1] === r.slice(2).reduce((t, x) => t + +x, 0), `${id}: ${r[0]} asked about ${r[1]}, the answers add up`); } });
await run('money, where it can change the decision', async () => {
  const dollars = t => +t.replace(/[$,]/g, '');
  await open('issues.html#issue=over:PART013', '.op .usd'); const avoided = (await page.locator('.op .usd').allInnerTexts()).map(dollars);
  ok(avoided.length === await page.locator('.op').count() && avoided.at(-1) === 0 && avoided[0] > avoided.at(-1), `over, spending avoided: ${avoided.join(', ')}`);
  await open('issues.html#issue=short:PART008', '.lead'); ok(/About \$[\d,]+ of sales would be lost\./.test(await text('.lead')), `short: ${await text('.lead')}`); ok(!await page.locator('.op .usd').count(), 'and no money on its options');
  // each issue says what it is worth and which money that is; in a group, what leaves stores without baskets is first, then the highest
  const list = await page.locator('.list > *').evaluateAll(a => a.map(e => e.matches('.gr') ? null : { what: e.querySelector('.ty').innerText + ' ' + e.querySelector('.wh').innerText, usd: e.querySelector('.mo i')?.innerText || '', kind: e.querySelector('.mo small')?.innerText || '', stores: /^Short|Store deliveries|Orders to pack/.test(e.querySelector('.ty').innerText + ' ' + e.querySelector('.wh').innerText) })), rows = list.filter(Boolean);
  ok(rows.every(r => /^Humid/.test(r.what) ? !r.usd : /^\$[\d,]+$/.test(r.usd) && r.kind), `${rows.length} issues, each with its money: ${[...new Set(rows.map(r => r.kind).filter(Boolean))].join(', ')}; none for humidity`);
  ok(list.every((r, n) => !r || !list[n - 1] || (list[n - 1].stores === r.stores ? dollars(list[n - 1].usd) >= dollars(r.usd || '0') : list[n - 1].stores)), 'in each group: stores without baskets first, then the highest value');
  await open('issues.html#issue=over:PART005', '.op .wn'); ok(/below its minimum/.test(await text('.op .wn')), await text('.op .wn'));
  await open('issues.html#issue=humidity', '.recs'); const readings = await page.locator('.recs tbody td').evaluateAll(a => a.filter(c => /^\d+%$/.test(c.innerText) && c.cellIndex < 3).map(c => [parseInt(c.innerText), !!c.querySelector('.off')])); ok(readings.some(r => r[1]) && readings.every(([v, off]) => off === v > 70), 'humidity: the readings above the limit are marked, and no others');
  await open('reports.html', '#send'); const said = (await text('#ptop')).match(/worth (\$[\d,]+), are not needed for store orders/), column = await page.locator('table').last().locator('tbody tr').evaluateAll(a => a.map(r => r.cells[3].innerText));
  ok(said && Math.abs(column.map(dollars).reduce((a, b) => a + b, 0) - dollars(said[1])) <= column.length, `report: ${said?.[1]} that can be cancelled is the sum of its rows`); });
await run('Baskets', async () => {
  await open('baskets.html', '.bars'); const n = async () => (await page.locator('.hit').evaluateAll(a => a.map(x => x.getAttribute('aria-label').match(/: ([\d,]+) baskets wanted, ([\d,]+) go out/).slice(1).map(v => +v.replace(/,/g, ''))))), days = await n();
  const waits = days.reduce((t, [w, o]) => t + w - o, 0), rows = async () => (await page.locator('#causes tbody tr').evaluateAll(a => a.map(r => +r.cells[2].innerText.replace(/,/g, '')))).reduce((a, b) => a + b, 0);
  ok(days.length > 30 && days.every(([w, o]) => o >= 0 && o <= w) && waits === await rows(), `${days.length} days; ${waits} baskets that wait are the sum of the components they wait for`); await shot('baskets');
  const i = days.findIndex(([w, o]) => w > o); await page.locator('.hit').nth(i).click(); ok(await rows() === days[i][0] - days[i][1], 'a day chosen shows what that day waits for'); await page.click('[data-view=recent]'); ok(JSON.stringify(await n()) !== JSON.stringify(days), 'and the rate stores order at gives other days'); });
await run('IRIS cannot be read', async () => {
  // figures that can no longer be refreshed are not left up as if they were current
  const other = await context.newPage(); await other.clock.install(); await other.goto(`${HR_URL}/crunchco/index.html`); await other.waitForSelector('section.area'); await other.route('**/crunchco/api/**', r => r.abort());
  for (let i = 0; i < 4 && !await other.locator('#lost').count(); i++) { await other.clock.runFor(61000); await other.waitForTimeout(500); }
  ok(/could not be read/.test(await other.locator('#page').innerText()) && !await other.locator('section.area').count(), 'the screen says so, and the old figures go');
  await other.unroute('**/crunchco/api/**'); await other.clock.runFor(61000); await other.waitForSelector('section.area', { timeout: 15000 }); ok(true, 'and comes back by itself'); await other.close(); });
await run('the buyer telephones', async () => { await open('issues.html#issue=lines', '#track'); ok(/telephone/.test(await text('#summary')), await text('#summary')); await page.locator('.seg button', { hasText: 'Ribbon & Box' }).first().click(); await page.locator('.op', { hasText: 'Enter the date from the call' }).waitFor(); await shot('telephone');
  const tel = async () => +(await text('#summary')).match(/(\d+) to telephone/)[1], before = await tel(); await decide('Enter the date from the call', { date: '2026-12-15', comment: 'Rang the supplier' }); await until('the date is recorded', async () => await tel() === before - 1 && /10 answered/.test(await text('#summary'))); await shot('telephoned'); });
await run('surplus orders', async () => { await open('issues.html#issue=over:PART014', '.cov'); await shot('over'); await decide('Cancel'); await until('cancelled', async () => !await page.locator('#track').count()); await shot('cancelled'); });
await run('receiving and inventory control', async () => { await open('issues.html#issue=dock', '#track'); await shot('receiving'); await decide('Found, book it in'); await until('booked in', async () => await answered('booked in') === 1);
  await open('issues.html#issue=week', '#track'); await shot('week'); await decide('Pick first'); await until('picked first', async () => /pick 2 first/.test(await text('#summary'))); });
await run('Reports', async () => { await open('reports.html', '#send'); await page.selectOption('select.ho >> nth=0', 'Discount'); await until('the decision is recorded', async () => await page.locator('select.ho').first().inputValue() === 'Discount' && /recorded/.test(await text('#said'))); await page.click('#send'); await until('sent', async () => /Last sent/.test(await text('.go .w')));
  await shot('report'); const [file] = await Promise.all([page.waitForEvent('download'), page.click('#download')]); ok(/short-dated-stock-2026-12-11\.csv/.test(file.suggestedFilename()), 'downloads ' + file.suggestedFilename()); await page.click('[data-id=season]'); ok(/projection/.test(await text('.note')), 'season comparison says it is a projection'); await shot('season'); });
await run('Settings', async () => { await open('settings.html', '.sett'); await page.waitForSelector('[data-setting=ToleranceDays]'); await page.fill('[data-setting=ToleranceDays]', '99'); await page.locator('form[data-group=late] [type=submit]').click(); ok(/from 0 to 14/.test(await text('form[data-group=late] .msg')), 'outside the range is refused');
  await page.fill('[data-setting=NoScanDays]', '6'); await page.fill('[data-setting=ToleranceDays]', '3'); await page.locator('form[data-group=late] [type=submit]').click(); await until('saved, with its last change', async () => /5 to 6/.test(await text('form[data-group=late]'))); await shot('settings'); await page.fill('[data-setting=NoScanDays]', '5'); await page.locator('form[data-group=late] [type=submit]').click(); await until('and back', async () => /6 to 5/.test(await text('form[data-group=late]')));
  await page.locator('.con').scrollIntoViewIfNeeded(); await shot('connections'); ok(await page.locator('.con tbody tr').count() === 8, '8 connections'); ok(/Answering/.test(await text('.con tr:has-text("sensor")')), 'the dock sensor: ' + await text('.con tr:has-text("sensor")')); ok(/^[\x20-\x7E\u00B7]+$/.test(await page.title()) && !/\u00C2/.test(await page.title()), 'title: ' + await page.title()); });
await run('closed, and sign out', async () => { await open('issues.html#filter=closed', '.cl'); ok(/Closed by IRIS: delivered, delivery recorded/.test(await text('.list')), 'what IRIS closed is listed'); ok(/[Rr]eplacement/.test(await text('.list')), 'what was decided is listed'); await shot('closed');
  await page.click('.mbtn'); await page.click('.mi.theme'); ok(await page.evaluate(() => !document.body.classList.contains('dark')), 'light'); await page.click('.mbtn'); await page.click('.mi.out'); await page.waitForSelector('#signin'); ok(true, 'signed out'); });
ok(!errors.length, 'no script errors' + (errors.length ? ': ' + errors.slice(0, 3).join(' | ') : '')); await browser.close(); console.log(`\n${failed} failed`); process.exit(failed ? 1 : 0);
