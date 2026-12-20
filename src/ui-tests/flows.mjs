// Runs the workflows against a test installation the way a person and the outside systems would: through SCO's REST
// APIs and the simulators. It changes data; run it on a disposable installation.
//   HR_URL=http://host:port  HR_USER=..  HR_PASSWORD=..  HR_IRIS="command that opens an IRIS session"  node src/ui-tests/flows.mjs [name]
import { execSync, exec } from 'node:child_process';
const { HR_URL, HR_USER, HR_PASSWORD, HR_IRIS } = process.env;
const auth = 'Basic ' + Buffer.from(`${HR_USER}:${HR_PASSWORD}`).toString('base64');
const call = async (method, path, body) => {
  const r = await fetch(HR_URL + path, { method, headers: { Authorization: auth, 'Content-Type': 'application/json' }, body: body && JSON.stringify(body) });
  const text = await r.text(); let json; try { json = JSON.parse(text); } catch { json = text; }
  if (!r.ok) throw new Error(`${method} ${path} -> ${r.status} ${text.slice(0, 200)}`);
  return json;
};
const sco = (m, p, b) => call(m, '/api/SC/' + p, b), sim = (m, p, b) => call(m, '/crunchco/sim/' + p, b);
// the calls behind the buttons of the screens
const our = (m, p, b) => call(m, '/crunchco/api/' + p, b);
const iris = line => execSync(HR_IRIS, { input: line + '\nhalt\n', encoding: 'utf8' });
const asOf = date => iris(`do ##class(CrunchCo.Settings).Set("AsOfDate","${date}")`);
const until = async (what, test, seconds = 240) => {
  for (const end = Date.now() + seconds * 1000; Date.now() < end; await new Promise(r => setTimeout(r, 5000))) { const v = await test(); if (v) return v; }
  throw new Error('waited ' + seconds + ' s for: ' + what);
};
const still = async (what, test, seconds) => { for (const end = Date.now() + seconds * 1000; Date.now() < end; await new Promise(r => setTimeout(r, 5000))) if (!await test()) throw new Error('did not stay: ' + what); };
let failed = 0; const ok = (good, what) => { console.log((good ? 'PASS ' : 'FAIL ') + what); if (!good) failed++; };
const issue = uid => sco('GET', 'scdata/v1/issues/' + uid), lot = uid => sco('GET', 'scdata/v1/productinventories/' + uid);
const analysis = i => i.latestAnalysis ?? {};
// issues waiting for a person, about records the KPI counts now (a test before this one may have moved the date)
const asking = async kpi => {
  // SCO's listing call fails for purchase order lines; there every waiting issue is taken
  const counted = await sco('GET', `scbi/v1/kpi/listings/${kpi}?pageSize=500`).then(rows => new Set(rows.map(r => r.uid)), () => null);
  const open = (await sco('GET', 'scdata/v1/issues?pageSize=500')).filter(i => i.triggerObjectId === kpi && i.status === 'workflow' && (!counted || counted.has(i.impactedObjectId)));
  return Promise.all(open.map(i => issue(i.uid)));
};
const answer = (uid, option, comment = 'flow test') => sco('POST', 'scbi/v1/completeissueworkflow/' + uid, { selectedOption: String(option), comment });
const finding = i => JSON.parse(analysis(i).supportingData || '{}'), options = i => analysis(i).scenarios ?? [];
const option = (i, text) => { const o = options(i).find(o => o.optionName.includes(text)); if (!o) throw new Error(`no option "${text}" in: ${options(i).map(o => o.optionName).join(' | ')}`); return o.optionNumber; };
// answer, wait for the issue to close, and give what came of it
const decide = async (i, text, comment) => {
  await answer(i.uid, option(i, text), comment);
  await until(`"${text}" to be carried out`, async () => { const now = await issue(i.uid); return now.status === 'closed' && !['decide', 'withReceiving', 'telephone'].includes(finding(now).outcome); });
  return finding(await issue(i.uid));
};
const record = (table, uid) => sco('GET', `scdata/v1/${table}/${uid}`);
const told = async ref => (await sim('GET', 'log')).filter(e => e.reference === ref).map(e => e.system + ' ' + e.what).sort().join(', ');

const flows = {
  async 'write off'() {
    const [i] = await until('an expired lot to decide on', async () => { const a = await asking('CCExpired'); return a.length && a; });
    const before = await lot(i.impactedObjectId);
    ok(analysis(i).scenarios?.length === 2, 'two options');
    await answer(i.uid, '1');
    await until('the issue to close', async () => (await issue(i.uid)).status === 'closed');
    ok((await told(i.impactedObjectId)) === 'bayline Scrap, ledgerline writeoffs', 'one posting and one scrap instruction: ' + await told(i.impactedObjectId));
    ok(+(await lot(i.impactedObjectId)).quantity === 0, `${before.quantity} units taken out of stock`);
    await still('closed', async () => (await issue(i.uid)).status === 'closed', 90); ok(true, 'stays closed');
  },
  async 'hold for a count'() {
    const [i] = await asking('CCExpired');
    await answer(i.uid, '2');
    await until('the issue to close', async () => (await issue(i.uid)).status === 'closed');
    await still('closed', async () => (await issue(i.uid)).status === 'closed', 120); ok(true, 'stays closed while the count is pending, although the lot is still expired');
    ok((await told(i.impactedObjectId)) === '', 'nothing sent');
    asOf(finding(await issue(i.uid)).until);
    try { await until('the question to come back', async () => (await issue(i.uid)).status === 'workflow', 400); ok(true, 'asked again when the day comes'); } finally { asOf('2026-12-11'); }
  },
  async 'solved before anyone answers, then back'() {
    const [i] = await asking('CCExpired'), units = (await lot(i.impactedObjectId)).quantity;
    await sco('PATCH', 'scdata/v1/productinventories/' + i.impactedObjectId, { quantity: 0 });
    await until('SCO to close the issue', async () => (await issue(i.uid)).status === 'closed');
    const tasks = () => /n=0/.test(iris(`set r=##class(%SQL.Statement).%ExecDirect(,"select count(*) n from EnsLib_Workflow.TaskResponse t join SC_Core_Data_Internal.IssueAnalysis a on a.workflowId=t.ID join SC_Data.Issue i on i.ID=a.issueId where t.TaskStatus_IsComplete=0 and i.uid='${i.uid}'") do r.%Next() write "n=",r.n`));
    await until('the task to be withdrawn', async () => tasks()); ok(true, 'task withdrawn');
    ok((await told(i.impactedObjectId)) === '', 'nothing sent');
    await sco('PATCH', 'scdata/v1/productinventories/' + i.impactedObjectId, { quantity: +units });
    await until('the issue to reopen', async () => (await issue(i.uid)).status === 'workflow', 400); ok(true, 'the same issue reopens and asks again');
  },
  async 'system down'() {
    const [i] = await asking('CCExpired');
    await sim('POST', 'ledgerline/outage', { seconds: 30 });
    await answer(i.uid, '1');
    await new Promise(r => setTimeout(r, 12000));
    ok(+(await lot(i.impactedObjectId)).quantity > 0 && (await told(i.impactedObjectId)) === '', 'nothing is done while the purchasing system is down');
    await until('the write-off to go through', async () => (await issue(i.uid)).status === 'closed');
    ok((await told(i.impactedObjectId)) === 'bayline Scrap, ledgerline writeoffs', 'retried, once each: ' + await told(i.impactedObjectId));
  },
  async 'a lost store delivery is sent again'() {
    const [i] = await until('a lost store delivery', async () => { const a = await asking('CCStoreDeliveryOverdue'); return a.length && a; });
    const f = await decide(i, 'replacement'), sent = await told(i.impactedObjectId);
    ok(f.outcome === 'replaced', 'outcome ' + f.outcome + ': ' + f.answer); ok(/bayline Replace/.test(sent) && /Claim/.test(sent), 'told: ' + sent);
    await still('closed', async () => (await issue(i.uid)).status === 'closed', 90); ok(true, 'stays closed');
  },
  async 'a lost store delivery is traced'() {
    const [i] = await asking('CCStoreDeliveryOverdue'); const f = await decide(i, 'trace'), sent = await told(i.impactedObjectId);
    ok(f.outcome === 'traced' && f.until > '2026-12-11', `outcome ${f.outcome} until ${f.until}`); ok(/Trace/.test(sent) && !/Replace/.test(sent), 'told: ' + sent);
  },
  async 'a lost inbound shipment is ordered again'() {
    const i = (await asking('CCInboundLate')).find(i => finding(i).outcome === 'decide'); const f = await decide(i, 'gain'), sent = await told(i.impactedObjectId);
    ok(f.outcome === 'reordered', 'outcome ' + f.outcome); ok(/ledgerline/.test(sent) && /Claim/.test(sent), 'told: ' + sent);
  },
  async 'goods found on the dock are booked in'() {
    const i = (await asking('CCInboundLate')).find(i => finding(i).outcome === 'withReceiving'); console.log('     options: ' + options(i).map(o => o.optionName).join(' | '));
    const f = await decide(i, options(i)[0].optionName), sent = await told(i.impactedObjectId); ok(f.outcome === 'bookedIn', `outcome ${f.outcome}, told: ${sent}`);
  },
  async 'a supplier gives a date by telephone'() {
    const all = (await asking('CCPurchaseLinesLate')).filter(i => finding(i).outcome === 'telephone'); const i = all[0];
    
    // SCO has noted the answer and the process has not carried it out yet: something asks for the issue to be checked again
    const again = new Promise(done => { const p = exec(HR_IRIS, (e, out) => done(out)); p.stdin.end(`set uid="${i.uid}" for t=1:1:6000 { set rs=##class(%SQL.Statement).%ExecDirect(,"select status from SC_Data.Issue where uid = ?",uid) do rs.%Next() quit:rs.%Get("status")'="workflow"  hang .01 }\nset o=##class(CrunchCo.Operation.IssueRecords).%New("Issue Records"),m=##class(CrunchCo.Msg.IssueCheck).%New(),m.IssueUid=uid,m.ProcessName="Purchase Line Not Shipped",sc=o.CheckAgain(m,.r) write "again: ",$select(sc:r.Busy,1:$system.Status.GetErrorText(sc)),!\nhalt\n`); });
    const f = await decide(i, 'date from the call', 'Ships 2026-12-15'); const said = (await again).match(/again: (.*)/)?.[1]; ok(said?.trim() === '1', 'not asked again while the answer is carried out: ' + said); ok(f.outcome === 'recorded', `outcome ${f.outcome}: ${f.answer}`);
    const l = await record('purchaseorderlines', i.impactedObjectId); ok(/^2026-12-15/.test(l.requestedShipDate), 'line ships ' + l.requestedShipDate);
    ok(/ledgerline Date/.test(await told(i.impactedObjectId)), 'told: ' + await told(i.impactedObjectId));
  },
  async 'a short component is covered'() {
    const [i] = await until('a shortage to decide on', async () => { const a = await asking('CCComponentShort'); return a.length && a; }, 400);
    console.log('     ' + options(i).map(o => `${o.recommended ? '*' : ''}${o.optionName} (${JSON.parse(o.supportingData).shortAfter} short after)`).join(' | '));
    const o = options(i).find(o => o.recommended) ?? options(i)[0], line = JSON.parse(o.supportingData).lineId, before = await record('purchaseorderlines', line), f = await decide(i, o.optionName);
    ok(f.outcome === 'supplierWait', `outcome ${f.outcome}: ${f.answer}`);
    const after = await until('the supplier to agree', async () => { const l = await record('purchaseorderlines', line); return l.requestedShipDate !== before.requestedShipDate && l; }, 120).catch(() => null);
    ok(!!after, after ? `line now ships ${after.requestedShipDate}, was ${before.requestedShipDate}` : `no reply from ${JSON.parse(o.supportingData).supplier}`);
  },
  async 'surplus orders are cancelled'() {
    const [i] = await until('a component over', async () => { const a = await asking('CCComponentOver'); return a.length && a; }, 400);
    console.log('     ' + options(i).map(o => `${o.recommended ? '*' : ''}${o.optionName}`).join(' | '));
    const advice = () => our('GET', 'tasks').then(t => t.issues.find(x => x.uid === i.uid).record.lines), before = await advice(), of = a => before.filter(l => l.advice.action === a);
    const chosen = options(i).find(o => o.recommended), data = JSON.parse(chosen.supportingData);
    ok(data.basketsWait === 0 && data.orderLines === of('CANCEL').length, `recommended: ${data.orderLines} lines, the ones that are not needed, and no basket waits`);
    const more = options(i).map(o => JSON.parse(o.supportingData)).find(d => d.choice === 'review'); if (more) ok(more.basketsWait > 0, `cancelling the lines to review as well could make ${more.basketsWait} baskets late`);
    const least = (await asking('CCComponentOver')).flatMap(x => options(x).map(o => JSON.parse(o.supportingData))).filter(d => d.choice === 'minimum');
    ok(least.length > 0 && least.every(d => d.basketsWait === 0 && /below its minimum/.test(d.warning)), `${least.length} components have lines that only keep the minimum: no basket waits without them, and each has a warning`);
    const f = await decide(i, chosen.optionName); ok(f.outcome === 'cancelled', `outcome ${f.outcome}: ${f.answer}`);
    await until('the order lines to be cancelled', async () => +iris(`set r=##class(%SQL.Statement).%ExecDirect(,"select count(*) n from SC_Data.PurchaseOrderLine where status='CANCELLED' and productId='${i.impactedObjectId}'") do r.%Next() write "n=",r.n`).match(/n=(\d+)/)[1] > 0, 120);
    ok((await sim('GET', 'log')).filter(e => e.system === 'ledgerline' && e.what === 'Cancel').length > 0, 'cancellations sent to Ledgerline');
  },
  async 'cancellations are checked again before they are sent'() {
    // the plan grows after the question was asked: the lines are needed, and nothing may be cancelled
    const [i] = (await asking('CCComponentOver')).sort((a, b) => JSON.parse(options(a)[0].supportingData).units - JSON.parse(options(b)[0].supportingData).units), name = options(i).find(o => o.recommended).optionName;
    const grow = by => iris(`set r=##class(%SQL.Statement).%ExecDirect(,"update SC_Data.DemandPlan set quantity = quantity * ${by}")`), gone = () => iris(`set r=##class(%SQL.Statement).%ExecDirect(,"select count(*) n from SC_Data.PurchaseOrderLine where status='CANCELLED' and productId='${i.impactedObjectId}'") do r.%Next() write "n=",r.n`).match(/n=(\d+)/)[1], before = gone();
    grow(8); try { const f = await decide(i, name); ok(f.outcome === 'left' && gone() === before, `${i.impactedObjectId}: ${f.answer}`); } finally { grow(0.125); }
  },
  async 'stock that leaves this week'() {
    const [i] = await asking('CCShipThisWeek'); const f = await decide(i, 'Hold'); ok(f.outcome === 'setAside', `outcome ${f.outcome}, told: ${await told(i.impactedObjectId)}`);
  },
  async 'a humid spell'() {
    const [i] = await asking('CCHumidity'); const f = await decide(i, 'handling'); ok(f.outcome === 'sent', `outcome ${f.outcome} until ${f.until}`);
  },
  async 'a decision is put aside'() {
    const [i] = await asking('CCComponentOver'), asked = Date.now(); await our('POST', 'putaside', { issue: i.uid, until: '2026-12-14', reason: 'Waiting for head office' });
    const took = Math.round((Date.now() - asked) / 1000); ok(took <= 10, `answered in ${took} s, with SCO still analysing the issues of the test before`);
    await until('the issue to close', async () => (await issue(i.uid)).status === 'closed'); await still('closed', async () => (await issue(i.uid)).status === 'closed', 120); ok(true, 'not asked again before the day');
    asOf('2026-12-14'); try { await until('the question to come back', async () => ['open', 'workflow'].includes((await issue(i.uid)).status), 300); ok(true, 'asked again on the day'); } finally { asOf('2026-12-11'); }
  },
  async 'a shortage nothing covers: keep the component'() {
    // the open orders of the component go, so none can be brought forward; the next day the question is asked again, also when
    // the flow before this one has had the shortage covered
    let again = false; const part = 'PART008', i = (await asking('CCComponentShort')).find(x => x.impactedObjectId === part), set = (to, was) => iris(`set r=##class(%SQL.Statement).%ExecDirect(,"update SC_Data.PurchaseOrderLine set status=${to} where productId='${part}' and status${was}") write r.%SQLCODE`);
    set("'CANCELLED'", "='ACTIVE'"); if (i) await our('POST', 'putaside', { issue: i.uid, until: '2026-12-12', reason: 'flow test' }); asOf('2026-12-12');
    try {
      const now = await until('the question with the new option', async () => { 
        const x = (await asking('CCComponentShort')).find(x => x.impactedObjectId === part); if (!x || options(x).some(o => /^Keep them/.test(o.optionName))) return x;
        // asked just before the orders went: have it asked once more
        if (!again) { again = true; await our('POST', 'putaside', { issue: x.uid, until: '2026-12-13', reason: 'flow test' }); asOf('2026-12-13'); } }, 400);
      console.log('     ' + options(now).map(o => `${o.recommended ? '*' : ''}${o.optionName}: ${o.description} ${JSON.parse(o.supportingData).downside}`).join(' | '));
      ok(!options(now).some(o => /^Bring forward/.test(o.optionName)), 'offered when no order can be brought forward');
      const f = await decide(now, 'Keep them'); ok(f.outcome === 'reserved', `outcome ${f.outcome}: ${f.answer}`); ok(/bayline Reserve/.test(await told(part)), 'told: ' + await told(part));
    } finally { set("'ACTIVE'", "='CANCELLED'"); asOf('2026-12-11'); }
  },
  async 'head office decides on short-dated stock'() {
    await our('POST', 'headoffice', { component: 'PART003', decision: 'Donate', comment: 'Harrisburg food bank' });
    const row = await until('the decision to show', async () => (await our('GET', 'reports')).components.find(c => c.component === 'PART003' && c.decision?.decision === 'Donate'), 30); ok(/food bank/.test(row.decision.comment), 'in the report, by ' + row.decision.by);
    const sent = (await sim('GET', 'log')).filter(e => e.system === 'bayline' && /PART003|Set|Hold|Donate/.test(JSON.stringify(e))); ok(sent.length > 0, 'the warehouse system is told: ' + [...new Set(sent.map(e => e.what))].join(', '));
  },
  async 'a carrier that does not answer'() {
    for (const carrier of ['fedex', 'ups', 'dhl']) await sim('POST', carrier + '/outage', { seconds: 420 });
    asOf('2026-12-12');
    try {
      const late = await until('a shipment that could not be checked', async () => (await our('GET', 'tasks')).issues.find(i => i.kpi === 'CCStoreDeliveryOverdue' && i.status !== 'closed' && i.finding.outcome === 'notChecked'), 400); ok(true, 'shown as not checked: ' + late.record.store);
      ok((await our('GET', 'tasks')).systems.length > 0, 'the screens say who is not answering');
      await until('IRIS to ask again by itself', async () => { const i = (await our('GET', 'tasks')).issues.find(i => i.uid === late.uid); return i.finding.outcome && i.finding.outcome !== 'notChecked'; }, 900); ok(true, 'checked when the carrier answers');
    } finally { asOf('2026-12-11'); }
  },
};
// Those that move the date come last: they raise and close many issues. The carrier outage is the first of them: it needs
// deliveries that became overdue by 12 Dec, and IRIS records those when another flow moves the date further.
const moves = ['a carrier that does not answer', 'a shortage nothing covers: keep the component', 'hold for a count', 'a decision is put aside'];
const order = Object.entries(flows).sort(([a], [b]) => moves.indexOf(a) - moves.indexOf(b));
for (const [name, run] of order) {
  if (process.argv[2] && !name.includes(process.argv[2])) continue;
  console.log('--- ' + name);
  try { await run(); } catch (e) { ok(false, e.message); }
}
console.log(failed ? `${failed} failed` : 'all passed'); process.exit(failed ? 1 : 0);
