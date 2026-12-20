// From SCO's issues to the problems a role works on. One problem is one row of the Issues list: every overdue store
// delivery together, one short component, all expired lots. IRIS gives facts (/tasks); the wording is here.
import { esc, num, usd, day, part, plural, sum, addDays, daysBetween } from './common.js';

// what each outcome is called in a summary line
const OUTCOME = {
  delivered: 'delivered, delivery recorded', newDate: 'on the way with a new date', replaced: 'sent again', traced: 'traced with the carrier', reordered: 'ordered again',
  withReceiving: 'delivered by the carrier\'s record but not scanned in', bookedIn: 'found and booked in', notChecked: 'not checked yet, the outside system is not answering',
  released: 'released to pick', movedUp: 'moved up the pick list', waits: 'waiting for a component', recorded: 'answered, date recorded', telephone: 'to telephone', waitingReply: 'waiting for a reply',
  shipped: 'shipped', cancelled: 'cancelled', supplierWait: "waiting for a supplier's reply", reserved: 'kept for the baskets that earn most', left: 'left as it is', covered: 'covered by deliveries on the way', written: 'written off', held: 'held for a count',
  pickFirst: 'picked first', setAside: 'set aside for head office', failed: 'could not be carried out', decide: 'to decide', review: 'put aside for review', checking: 'being checked', gone: 'no longer late',
};
export const outcomeText = o => OUTCOME[o] || o;
const strip = s => (s || '').replace(/ \((\d+ (ct|pk|oz))\)/g, '');
const stepText = i => steps(i).map(s => s[1]).join(' ');
const steps = i => (i.finding.checked || []).map(x => [x.slice(0, 5), strip(x.slice(6))]);

// what IRIS worked out about an open order line
const ADVICE = { NEVER: 'Not needed', ASK: 'Not needed. It may have shipped', MINIMUM: 'Review. It keeps stock above the minimum', HARDER: 'Review. It could be needed if demand rises or deliveries are late', LATE: 'Needed and late', NEEDED: 'Needed', PLAN: 'No advice, because the plan ends too soon', ORDERS: 'No advice, because too few store orders were received', RECORD: 'No advice, because a record cannot be read' };
const adviceText = a => !a ? 'Being worked out' : `${ADVICE[a.reason.toUpperCase()]}.${['CANCEL', 'REVIEW'].includes(a.action) ? ` Ask by ${day(a.askBy)}.` : ''}`;

// ---- the state of one issue, one of six: checking, waiting, awaiting, failed, notchecked, closed
function stateOf(i, asOf) {
  const f = i.finding;
  if (i.status === 'closed') return f.until > asOf && f.outcome !== 'delivered' ? { k: 'waiting', until: f.until } : { k: 'closed' };
  if (i.status === 'workflow' && i.role) return { k: 'awaiting', role: i.role };
  if (f.outcome === 'notChecked') return { k: 'notchecked' };
  if (f.outcome === 'failed') return { k: 'failed' };
  return f.outcome && f.outcome !== 'decide' && i.analysis === 'completed' ? { k: 'waiting', until: f.until } : { k: 'checking' };
}
export const stateText = (s, roles) => ({ checking: 'Checking', waiting: s.until ? `Waiting until ${day(s.until)}` : 'Waiting', awaiting: s.role && roles && !roles.includes(s.role) ? `With ${s.role.toLowerCase()}` : 'To decide', failed: 'Action failed', notchecked: 'Not checked', closed: 'Closed' })[s.k];
const bucketOf = (i, s) => s.k === 'awaiting' ? (['withReceiving', 'telephone'].includes(i.finding.outcome) ? i.finding.outcome : 'decide') : s.k === 'checking' ? 'checking' : i.finding.outcome || 'gone';

// how soon a decision is needed; a problem that waits for no one has no urgency
const urgency = (due, asOf) => { if (!due) return 'Today'; const d = daysBetween(asOf, due); return d < 0 ? 'Overdue' : d === 0 ? 'Today' : d <= 3 ? 'Within three days' : d <= 7 ? 'Within a week' : 'Later'; };
const names = list => list.length < 2 ? list.join('') : list.slice(0, -1).join(', ') + ' and ' + list.at(-1);
const first = list => [...list].sort()[0] || '';
const date10 = s => (s || '').slice(0, 10);
const records = items => items.map(x => x.i.record);
const count = (items, bucket) => items.filter(x => x.bucket === bucket).length;
// what the records are worth, and which money it is
const worth = (items, kind) => [sum(records(items).map(x => x.value)), kind];
// what is still open: the figure of a problem is what is left, the summary line says what became of the rest
const openOf = items => items.filter(x => x.i.status !== 'closed');

// what the carriers said: one line each, the shipments asked about divided by the answer. The parts add up to the number asked
const ANSWERS = [['delivered', 'delivered'], ['withReceiving', 'not scanned in'], ['bookedIn', 'booked in'], ['newDate', 'new date'], ['gone', 'no longer late'], ['shipped', 'shipped'], ['decide', 'cannot account for'], ['review', 'put aside'], ['replaced', 'sent again'], ['reordered', 'ordered again'], ['traced', 'traced'], ['notChecked', 'no answer'], ['checking', 'being checked'], ['failed', 'action failed']];
const SETTLED = ['delivered', 'newDate', 'gone', 'shipped'];
function tally(items) {
  const by = {}; for (const it of items) (by[it.i.record.carrier] ||= []).push(it);
  const cols = ANSWERS.filter(([o]) => count(items, o));
  return { cols: ['asked', ...cols.map(c => c[1])], rows: Object.entries(by).sort().map(([carrier, list]) => [carrier, list.length, ...cols.map(([o]) => count(list, o))]) };
}
function askedCarriers(items) {
  const at = first(items.flatMap(x => steps(x.i).map(s => s[0]))), settled = sum(SETTLED.map(o => count(items, o)));
  return `Asked the carriers${at ? ` at ${at}` : ''} about ${items.length} late ${plural(items.length, 'shipment', 'shipments')}${settled ? ` and settled ${settled}` : ''}.`;
}
// the same step for many records is said once, with the number
function countedSteps(items, one, many, same = t => t) {
  const by = new Map(); for (const it of items) for (const [at, said] of steps(it.i)) { const text = same(said), x = by.get(text) || { at, n: 0 }; x.n++; if (at < x.at) x.at = at; by.set(text, x); }
  return [...by].map(([text, x]) => [x.at, items.length > 1 ? `${x.n} ${plural(x.n, one, many)}: ${text}` : text]);
}

// ---- the kinds of problem: which issues, how a record is shown, what is said about them
const lostOf = items => items.filter(x => ['decide', 'review'].includes(x.bucket));
const unique = list => [...new Set(list.filter(Boolean))];
const days = list => names(unique(list.map(date10).sort()).map(day));
const KINDS = [
  { kpi: 'CCStoreDeliveryOverdue', who: 'Store delivery overdue', id: 'store', baskets: true, name: 'Store deliveries overdue', word: 'Late', label: 'Store deliveries', tab: r => [r.store, `${num(r.units)} ${plural(r.units, 'basket', 'baskets')}, due ${day(date10(r.due))}`], about: i => stepText(i), one: 'shipment', many: 'shipments', title: 'Shipments', always: ['delivered', 'newDate', 'decide'],
    order: ['delivered', 'newDate', 'decide', 'notChecked', 'replaced', 'traced'], cols: [['Store'], ['Baskets', 1], ['Shipped'], ['Committed arrival'], ["Carrier's answer"]],
    cells: (r, i) => [esc(r.store), num(r.units), day(date10(r.shipped)), day(date10(r.due)), esc(i.finding.answer)],
    say(items, f) {
      const r = records(items), shipped = r.map(x => date10(x.shipped)).sort();
      const left = openOf(items), lr = records(left), baskets = sum(lr.map(x => x.units)), lost = lostOf(left), lostR = records(lost), stores = unique(lostR.map(x => x.store));
      return { qty: [baskets, 'baskets'], money: worth(left, 'of sales'), due: first((left.length ? lr : r).map(x => date10(x.due))), did: askedCarriers(items), tally: tally(items),
        chain: `Of ${num(f.outbound.shipments)} shipments in transit to stores, ${num(f.outbound.pastPromise)} are past the date promised.`,
        what: lost.length && lost.length === left.length ? `${names(unique(lostR.map(x => x.carrier)))} cannot account for ${lost.length} ${plural(lost.length, 'shipment', 'shipments')} to stores.`
          : left.length ? `${num(baskets)} ${plural(baskets, 'basket', 'baskets')} on ${left.length} ${plural(left.length, 'shipment', 'shipments')} ${plural(left.length, 'is', 'are')} overdue at stores.` : `${num(sum(r.map(x => x.units)))} baskets on ${items.length} ${plural(items.length, 'shipment', 'shipments')} were overdue at stores.`,
        brief: lost.length ? `${names(stores)} ${plural(stores.length, 'is', 'are')} waiting for ${num(sum(lostR.map(x => x.units)))} baskets, due ${days(lostR.map(x => x.due))}.` : `Every shipment is accounted for. Carriers collected them between ${day(shipped[0])} and ${day(shipped.at(-1))}.` };
    } },

  { kpi: 'CCComponentShort', who: 'Component short', id: 'short', baskets: true, word: 'Short', single: true, one: 'delivery', many: 'deliveries', title: 'Deliveries of this component, as the chart counts them', chart: true, noState: true,
    cols: [['Supplier'], ['Units of this component', 1], ['Was expected'], ["Carrier's new date"], ['Counted from']],
    rowText: { newDate: 'late with a new date', noDate: 'late with no new date yet', transit: 'in transit', order: 'on order, not shipped yet' },
   
    rows: (i, f) => i.record.inbound.map(x => {
      const late = x.kind === 'shipment' && date10(x.due) < f.asOf, at = date10(x.newDate || x.due), from = at <= f.asOf ? addDays(f.asOf, 1) : at;
      return { late, at: from, bucket: x.kind === 'order' ? 'order' : !late ? 'transit' : x.newDate ? 'newDate' : 'noDate',
        cells: [esc(x.supplier), num(x.units), day(date10(x.due)), x.kind === 'order' ? 'Not shipped yet' : x.newDate ? day(date10(x.newDate)) : late ? 'None yet' : '', day(from)] };
    }).sort((a, b) => b.late - a.late || a.at.localeCompare(b.at)),
    say([{ i }], f) {
      const r = i.record, n = num(r.basketsShort), dated = r.inbound.filter(x => x.kind === 'shipment' && date10(x.due) < f.asOf && x.newDate).length, rec = i.options.find(o => o.recommended), asked = i.status === 'workflow';
      return { name: `Component shortage: ${part(r.name)}`, qty: [r.basketsShort, 'baskets'], money: [r.salesShort, 'lost sales'], due: asked && rec?.shipBy ? rec.shipBy : asked && rec?.choice === 'keep' ? f.asOf : r.due, // every day packed before it is kept uses some of it
        what: r.basis === 'orders' ? `${n} baskets due ${r.due <= f.asOf ? 'today' : day(r.due)} cannot be packed.` : `${n} planned baskets cannot be made by ${day(r.due)}.`,
        brief: strip(i.cause) + (asked && r.salesShort ? ` About ${usd(Math.round(r.salesShort / 100) * 100)} of sales would be lost.` : ''), did: `${dated ? `Got new dates for ${dated} late ${plural(dated, 'shipment', 'shipments')}. ` : ''}${steps(i).map(x => x[1]).filter(x => /Scenario Analysis/.test(x)).join(' ')}`.trim() };
    } },

  { kpi: 'CCExpired', who: 'Expired stock', id: 'expired', name: 'Inventory expired', word: 'Expired', label: 'Lots on hand', open: true, together: true, one: 'lot', many: 'lots', title: 'Expired lots', order: ['decide', 'written', 'held'], cols: [['Component'], ['Lot expiry'], ['Units', 1], ['Value', 1]],
    cells: r => [esc(part(r.name)), day(date10(r.due)), num(r.units), usd(Math.round(r.value))], sortBy: r => date10(r.due),
    apart: r => r.category === 'Packaging', apartTitle: 'Packaging. Its expiry date is a default set at receipt, not a shelf life, so it is counted before it is scrapped.',
    say(items) {
      const left = openOf(items), held = records(items).filter(x => x.units > 0), r = left.length ? records(left) : held.length ? held : records(items), n = r.length, units = sum(r.map(x => x.units)), value = sum(r.map(x => Math.round(x.value)));
      return { qty: [units, 'units'], money: [value, 'write-off'], due: first(r.map(x => date10(x.due))), checked: countedSteps(items, 'lot', 'lots'), what: left.length ? `${n} ${plural(n, 'lot is', 'lots are')} past expiry and on hand: ${num(units)} units worth ${usd(value)}.` : `${items.length} ${plural(items.length, 'lot was', 'lots were')} past expiry.`,
        label: `${n} ${plural(n, 'lot', 'lots')} on hand`, brief: `The oldest expired on ${day(first(r.map(x => date10(x.due))))}. The units stay in the stock records until they are written off.` };
    },
    // one decision for every lot that waits; packaging, whose date is nominal, is counted rather than scrapped
    joint(list) {
      const pack = list.filter(x => x.i.record.category === 'Packaging'), food = list.filter(x => !pack.includes(x)), n = list.length;
      const value = l => usd(sum(records(l).map(x => Math.round(x.value)))), pick = (l, text) => Object.fromEntries(l.map(x => [x.i.uid, x.i.options.find(o => o.name.startsWith(text))?.number]));
      const hold = list[0].i.options.find(o => o.name.startsWith('Hold'))?.does || '', countOn = (hold.match(/ on (\w{3} \d+ \w{3})/) || [])[1];
      const out = [];
      if (food.length && pack.length) out.push({ id: 'split', name: `Write off the ${food.length} food ${plural(food.length, 'lot', 'lots')}, count the packaging`, does: `Posts the write-off to Ledgerline and sends a scrap instruction to Bayline. The packaging stays in the stock records until a count${countOn ? ' on ' + countOn : ''}.`,
        downside: `${value(food)} of stock is written off.`, recommended: true, why: 'Expired food cannot ship. The packaging date is not a shelf life.', numbers: { ...pick(food, 'Write off'), ...pick(pack, 'Hold') } });
      out.push({ id: 'writeoff', name: n === 1 ? 'Write off the lot' : `Write off all ${n} lots`, does: 'Posts the write-off to Ledgerline and sends a scrap instruction to Bayline.', downside: `${value(list)} of stock is written off.${food.length && pack.length ? ' The packaging may still be usable.' : ''}`,
        recommended: !pack.length, why: 'Expired stock cannot ship.', numbers: pick(list, 'Write off') });
      out.push({ id: 'hold', name: n === 1 ? 'Hold for a count' : `Hold all ${n} lots for a count`, does: hold.replace('the lot', plural(n, 'the lot', 'the lots')), downside: `${num(sum(records(list).map(x => x.units)))} expired units stay on the shelf until then.`,
        recommended: !food.length, why: 'The packaging date is not a shelf life.', numbers: pick(list, 'Hold') });
      return out;
    } },

  { kpi: 'CCLateToPack', who: 'Late to pack', id: 'packing', baskets: true, name: 'Sales orders overdue to pack', word: 'Late', label: 'Orders to pack', tab: r => [r.store, r.basket], about: i => stepText(i), one: 'line', many: 'lines', title: 'Order lines', order: ['released', 'movedUp', 'waits', 'decide'], cols: [['Store'], ['Basket'], ['Baskets', 1], ['Committed ship date'], ['Action taken']],
    cells: (r, i) => [esc(r.store), esc(r.basket), num(r.units), day(date10(r.due)), esc(i.finding.answer || '')],
    say(items, f) {
      const r = records(items), n = items.length, released = count(items, 'released'), moved = count(items, 'movedUp');
      return { qty: [n, plural(n, 'line', 'lines')], money: worth(items, 'of sales'), due: first(r.map(x => date10(x.due))), checked: countedSteps(items, 'line', 'lines'), what: `${n} order ${plural(n, 'line is', 'lines are')} more than ${f.toleranceDays} days past the ship date.`,
        brief: `${released ? `Bayline had not released ${released} of the lines to pick.${moved ? ` ${moved} ${plural(moved, 'was', 'were')} released but not picked.` : ''}` : 'The lines were released to pick but not picked.'} ${num(sum(r.map(x => x.units)))} baskets for ${new Set(r.map(x => x.store)).size} stores are late.` };
    } },

  { kpi: 'CCShipThisWeek', who: 'Ship this week', id: 'week', name: 'Lots turning short-dated this week', word: 'Expiring', label: 'Lots turning short-dated', tab: r => [part(r.name), `${num(r.units)} units, last day ${day(r.lastDay)}`], about: i => strip(i.impact), one: 'lot', many: 'lots', title: 'Lots', itemNoun: 'Lot', order: ['pickFirst', 'decide', 'setAside'], cols: [['Component'], ['Lot expiry'], ['Last day to ship'], ['Units', 1], ['Result']],
    cells: (r, i) => [esc(part(r.name)), day(date10(r.due)), day(r.lastDay), num(r.units), esc(i.finding.answer || '')],
    say(items, f) {
      const r = records(items), n = items.length, units = sum(r.map(x => x.units));
      return { qty: [units, 'units'], money: worth(items, 'at cost'), due: first(r.map(x => x.lastDay)), checked: countedSteps(items, 'lot', 'lots', t => t.replace(/ to \w{3} \d+ \w{3} read/, ' read')), what: `${n} ${plural(n, 'lot becomes', 'lots become')} short-dated this week: ${num(units)} units.`,
        brief: `Stores take goods with more than ${f.shelfDays} days before expiry. What is not shipped by its last day cannot go to a store.`,
        did: `Compared ${n} ${plural(n, 'lot', 'lots')} with store orders and the plan.${count(items, 'pickFirst') ? ` Told Bayline to pick ${count(items, 'pickFirst')} first.` : ''}` };
    } },

  { kpi: 'CCPurchaseLinesLate', who: 'Purchase line not shipped', id: 'lines', name: 'Purchase lines not shipped', word: 'Late', label: 'Purchase lines, not shipped', tab: r => [part(r.name), `${num(r.units)} units, ${r.supplier}`], about: i => `${stepText(i)} ${strip(i.impact)}`.trim(), one: 'line', many: 'lines', title: 'Order lines', itemNoun: 'Order line', always: ['recorded', 'decide', 'waitingReply', 'telephone'], order: ['recorded', 'decide', 'waitingReply', 'telephone', 'cancelled'],
    cols: [['Supplier'], ['Component'], ['Units', 1], ['Requested ship date'], ['Asked'], ['Reply']],
    cells: (r, i) => [esc(r.supplier), esc(part(r.name)), num(r.units), day(date10(r.was || r.due)), r.askedAt ? r.askedAt.slice(11, 16) : r.method === 'telephone' ? 'Not asked: telephone' : '', esc(i.finding.outcome === 'telephone' ? '' : i.finding.answer || '')],
    say(items, f) {
      const all = records(items), left = openOf(items), r = records(left), n = left.length, short = records(f.issues.filter(i => i.kpi === 'CCComponentShort' && i.status !== 'closed').map(i => ({ i }))), forShort = r.filter(x => short.some(s => s.component === x.component));
      const asked = items.filter(x => x.i.record.askedAt), tel = items.filter(x => x.bucket === 'telephone'), replied = items.filter(x => steps(x.i).some(s => /Replied/.test(s[1]))), suppliers = list => new Set(records(list).map(x => x.supplier));
      const which = unique(forShort.map(x => part(x.name))), phoned = [...suppliers(tel)];
      return { qty: [n, plural(n, 'line', 'lines')], money: worth(left, 'at cost'), due: first((n ? r : all).map(x => date10(x.was || x.due))), what: n ? `${n} order ${plural(n, 'line is', 'lines are')} more than ${f.toleranceDays} days past the ship date.` : `${items.length} order ${plural(items.length, 'line was', 'lines were')} more than ${f.toleranceDays} days past the ship date.`,
        brief: forShort.length ? `${forShort.length} of the lines ${plural(forShort.length, 'is', 'are')} for ${names(which)}, which ${plural(which.length, 'is', 'are')} short.` : 'None of the lines is for a short component.',
        checked: [asked.length && [first(asked.map(x => x.i.record.askedAt.slice(11, 16))), `Requests sent to ${suppliers(asked).size} suppliers for ${asked.length} lines.`],
          tel.length && [steps(tel[0].i)[0]?.[0] || '', `${names(phoned)} ${plural(phoned.length, 'takes', 'take')} requests by telephone only. No request sent for ${tel.length} ${plural(tel.length, 'line', 'lines')}.`],
          replied.length && [first(replied.map(x => steps(x.i)[0][0])), `${suppliers(replied).size} suppliers replied for ${replied.length} lines. ${count(items, 'recorded')} dates recorded in Ledgerline and SCO.`]].filter(Boolean) };
    } },

  { kpi: 'CCInboundLate', who: 'Inbound not received', id: 'inbound', name: 'Inbound not received', word: 'Late', label: 'Inbound shipments', tab: r => [r.supplier, `${num(r.units)} units, due ${day(date10(r.due))}`], about: i => `${names(i.record.components.map(c => part(c.name)))}. ${stepText(i)}`, one: 'shipment', many: 'shipments', title: 'Shipments', itemNoun: 'Shipment', always: ['newDate', 'withReceiving', 'decide'], order: ['newDate', 'withReceiving', 'decide', 'notChecked', 'bookedIn', 'reordered', 'traced'],
    cols: [['Supplier'], ['Components'], ['Units', 1], ['Was expected'], ["Carrier's answer"]], cells: (r, i) => [esc(r.supplier), esc(r.components.map(c => part(c.name)).join(', ')), num(r.units), day(date10(r.due)), esc(i.finding.answer || '')],
    say(items, f) {
      const r = records(items), left = openOf(items), lr = records(left), n = left.length, dock = count(items, 'withReceiving'), units = sum(lr.map(x => x.units)), lost = lostOf(left);
      const parts = [dock && `${dock} the ${plural(dock, 'carrier says was', 'carriers say were')} delivered`, lost.length && `${lost.length} ${names(unique(records(lost).map(x => x.carrier)))} cannot account for`].filter(Boolean);
      return { qty: [units, 'units'], money: worth(left, 'at cost'), due: first((n ? lr : r).map(x => date10(x.due))), did: askedCarriers(items), tally: tally(items),
        chain: `Of ${num(f.inbound.shipments)} shipments in transit from suppliers, ${num(f.inbound.pastExpected)} are past the date expected.`,
        what: n ? `${n} late ${plural(n, 'shipment is', 'shipments are')} not received${parts.length ? ': ' + names(parts) : ''}.` : `${items.length} inbound ${plural(items.length, 'shipment was', 'shipments were')} more than ${f.toleranceDays} days late.`,
        brief: n ? `${num(units)} units are not in stock until they are found or replaced.` : 'Every shipment is accounted for.' };
    } },
  // the same issues, for the role that looks for goods the carrier says it delivered
  { kpi: 'CCInboundLate', who: 'Inbound delivered, not scanned in', id: 'dock', only: i => i.options.some(o => o.name.startsWith('Found')), name: 'Delivered, not scanned in', word: 'Unscanned', label: 'Delivered, not scanned in', tab: r => [r.supplier, `${num(r.units)} units, due ${day(date10(r.due))}`], about: i => `${names(i.record.components.map(c => part(c.name)))}. ${stepText(i)}`, one: 'shipment', many: 'shipments', title: 'Shipments', itemNoun: 'Shipment', order: ['withReceiving', 'bookedIn', 'traced'],
    cols: [['Supplier'], ['Components'], ['Units', 1], ['Was expected'], ["Carrier's answer"]], cells: (r, i) => [esc(r.supplier), esc(r.components.map(c => part(c.name)).join(', ')), num(r.units), day(date10(r.due)), esc(i.finding.answer || '')],
    say(items, f) {
      const left = items.filter(x => x.s.k === 'awaiting'), n = left.length, units = sum(records(n ? left : items).map(x => x.units));
      return { qty: [units, 'units'], money: worth(n ? left : items, 'at cost'), due: f.asOf, did: askedCarriers(items), tally: tally(items), what: n ? (n === 1 ? 'The carrier says 1 shipment was delivered. It was not scanned in.' : `The carriers say ${n} shipments were delivered. None was scanned in.`) : 'Every shipment is accounted for.',
        brief: 'The units do not count as stock until they are booked in.' };
    } },

  { kpi: 'CCComponentOver', who: 'Component over', id: 'over', word: 'Over', single: true, one: 'open order line', many: 'open order lines', title: 'Open orders for this component, by requested ship date', chart: true, noState: true, cols: [['Supplier'], ['Units', 1], ['Cost', 1], ['Requested ship date'], ['What IRIS found']],
    rowText: { CANCEL: 'not needed', REVIEW: 'to review before they ship', CHASE: 'late from the supplier', KEEP: 'needed' },
    rows: i => i.record.lines.map(l => ({ bucket: l.advice?.action || 'KEEP', cells: [esc(l.supplier), num(l.units), l.advice ? usd(l.advice.value) : '', day(l.shipBy) + (l.firstShipBy && l.firstShipBy !== l.shipBy ? `, first ${day(l.firstShipBy)}` : ''), esc(adviceText(l.advice))] })),
    say([{ i }], f) {
      const r = i.record, of = a => r.lines.filter(l => l.advice?.action === a), money = a => usd(sum(of(a).map(l => l.advice.value))), first = of('CANCEL').map(l => l.advice.askBy).sort()[0], harder = of('REVIEW').filter(l => l.advice.reason === 'HARDER'), later = harder.length, keeps = of('REVIEW').length - later;
      return { name: `Over-ordered: ${part(r.name)}`, qty: [r.cancel, 'units'], money: [sum(of('CANCEL').map(l => l.advice.value)), 'to save'], due: first || f.asOf, what: `${num(r.cancel)} of the ${num(r.onOrder)} units on order are not needed. They cost ${money('CANCEL')}.`,
        brief: `${num(r.canShip)} units in stock can ship and ${num(r.inTransit)} are in transit.${later ? ` ${later} more ${plural(later, 'line', 'lines')}, ${usd(sum(harder.map(l => l.advice.value)))}, could be needed. Review ${plural(later, 'it before it ships', 'them before they ship')}.` : ''}${keeps ? ` ${keeps} ${plural(keeps, 'line only keeps', 'lines only keep')} stock above the minimum.` : ''}` };
    } },

  { kpi: 'CCHumidity', who: 'Humidity', id: 'humidity', single: true, name: 'Humidity above limit', word: 'Humid', label: 'Above the limit', open: true, forecast: true, one: 'day', many: 'days', title: 'Humidity at the warehouse', noState: true, cols: [['Day'], ['Forecast', 1], ['Measured', 1], ['Limit', 1]], rowText: { above: 'above the limit', under: 'under it' },
    rows: i => { const pct = v => v === '' ? '' : v > i.record.limit ? `<span class="off">${v}%</span>` : v + '%'; return (i.record.readings || []).map(d => ({ bucket: Math.max(d.forecast || 0, d.measured || 0) > i.record.limit ? 'above' : 'under', cells: [day(d.date), pct(d.forecast), pct(d.measured), i.record.limit + '%'] })); },
    say([{ i }]) {
      const r = i.record, days = plural(r.days, 'day', 'days'), both = (r.readings || []).filter(d => d.forecast !== '' && d.measured !== '').at(-1);
      return { qty: [r.days, days], due: r.from, what: `Forecast humidity is above ${r.limit}% for ${r.days} ${days}, ${day(r.from)} to ${day(r.to)}. Peak ${r.peak}%.`,
        brief: strip(i.impact), ...(both ? { note: `The dock follows the outside air: on ${day(both.date)} the forecast was ${both.forecast}% and the dock measured ${both.measured}%.` } : {}) };
    } },
];

// ---- the problems of every role
export function buildProblems(f) {
  const out = [];
  for (const kind of KINDS) {
    const mine = f.issues.filter(i => i.kpi === kind.kpi && (!kind.only || kind.only(i))).map(i => { const s = stateOf(i, f.asOf); return { i, s, bucket: bucketOf(i, s) }; })
      .filter(x => x.s.k !== 'closed' || x.i.closedAt.slice(0, 10) === f.asOf); // what was closed on an earlier day is in the Closed tab only
    const groups = kind.single ? mine.filter(x => x.i.status !== 'closed').map(x => [x]) : mine.length ? [mine] : [];
    for (const items of groups) out.push(problem(kind, items, f));
  }
  return out;
}
// a record that another kind of problem of the same KPI shows is decided there
const elsewhere = (kind, i) => KINDS.some(k => k !== kind && k.kpi === kind.kpi && k.only?.(i));
function problem(kind, items, f) {
  const one = kind.single ? items[0] : null, waiting = items.filter(x => x.s.k === 'awaiting' && !elsewhere(kind, x.i)), role = waiting[0]?.s.role || f.who[kind.who], open = items.filter(x => x.s.k !== 'closed');
  const p = { kind, id: one ? `${kind.id}${one.i.record.component ? ':' + one.i.record.component : ''}` : kind.id, role, items, waiting, name: kind.name, label: kind.single && one.i.record.component ? part(one.i.record.name) : kind.label, checked: one && steps(one.i), ...kind.say(items, f) };
  p.decisions = kind.together && waiting.length ? 1 : waiting.length;
  p.state = stateTogether(items, open, waiting);
  p.urgency = p.state.k === 'awaiting' ? urgency(p.due, f.asOf) : '';
  p.red = p.urgency === 'Overdue';
  p.component = kind.chart ? one.i.record.component : null;
  p.summary = summary(kind, items, one, f);
  // what IRIS did, in one line; the steps are listed when that line does not already say them
  const all = (p.checked || []).map(x => x[1]).join(' '), counted = p.summary.total ? `${num(p.summary.total)} ${p.summary.unit}. ${p.summary.parts.map(x => `${num(x.n)} ${x.text}.`).join(' ')}` : '';
  p.counted = counted; p.did ||= !kind.single && counted || all; p.steps = p.checked && p.did !== all ? p.checked : [];
  return p;
}
// the state of a problem: a decision first, then a failure, then what is being checked, then the first day something is due
function stateTogether(items, open, waiting) {
  if (waiting.length) return { k: 'awaiting' };
  if (!open.length) return { k: 'closed' };
  const has = k => open.find(x => x.s.k === k)?.s, dated = open.filter(x => x.s.until).map(x => x.s.until).sort()[0];
  return has('failed') || has('checking') || (dated ? { k: 'waiting', until: dated } : has('notchecked') || { k: 'waiting' });
}
// the first number, then that number divided: the parts always add up to it
function summary(kind, items, one, f) {
  const rows = kind.rows ? kind.rows(one.i, f) : items, n = {}; for (const r of rows) n[r.bucket] = (n[r.bucket] || 0) + 1;
  const text = kind.rowText || OUTCOME, order = kind.rowText ? Object.keys(kind.rowText) : [...kind.order, ...Object.keys(n).filter(b => !kind.order.includes(b))];
  const parts = order.filter(b => n[b] || kind.always?.includes(b)).map(b => ({ n: n[b] || 0, text: text[b] || b }));
  // one part that is the whole says nothing the headline does not
  return parts.length === 1 && parts[0].n === rows.length ? { total: 0, parts: [] } : { total: rows.length, unit: plural(rows.length, kind.one, kind.many), parts };
}

const RANK = { Overdue: 0, Today: 0, 'Within three days': 1, 'Within a week': 2, Later: 3, '': 4 };
// the order of the list: what waits for a decision, then what is most urgent; a forecast is last
// every problem of the roles the person holds, together
export const problemsOf = (problems, roles) => problems.map((p, n) => ({ p, n })).filter(x => roles.includes(x.p.role))
  .sort((a, b) => !!a.p.kind.forecast - !!b.p.kind.forecast || (a.p.state.k !== 'awaiting') - (b.p.state.k !== 'awaiting') || RANK[a.p.urgency] - RANK[b.p.urgency] || a.n - b.n).map(x => x.p);
export const isOpen = p => p.state.k !== 'closed';

// the list, in the order to work through it: by when to act. In each group, what leaves stores without baskets is first, then what is worth most
export function groupsOf(list) {
  const out = [['Overdue', 'since'], ['Today', ''], ['This week', 'decide by'], ['Later', 'decide by'], ['Nothing to decide', '']].map(([name, dates]) => ({ name, dates, list: [] }));
  const at = p => p.state.k === 'failed' ? 1 : p.state.k !== 'awaiting' ? 4 : { Overdue: 0, Today: 1, Later: 3 }[p.urgency] ?? 2, when = p => (p.state.k === 'awaiting' ? p.due : p.state.until) || '';
  for (const p of list) out[at(p)].list.push(p);
  for (const g of out) g.list.sort((a, b) => !!b.kind.baskets - !!a.kind.baskets || (b.money?.[0] ?? -1) - (a.money?.[0] ?? -1) || when(a).localeCompare(when(b)));
  if (out[4].list.some(p => p.state.until)) out[4].dates = 'IRIS looks again';
  return out.filter(g => g.list.length);
}

// ---- what a person can decide: the whole problem, or one record of it
export function decisionOf(p, selected) {
  if (p.kind.together) return p.waiting.length ? { id: p.id, issues: p.waiting.map(x => x.i.uid), options: p.kind.joint(p.waiting) } : null;
  const it = p.items.find(x => x.i.uid === selected) || p.waiting[0] || (p.kind.single ? p.items[0] : null); if (!it) return null;
  const mine = p.waiting.includes(it), uid = it.i.uid;
  return { id: uid, item: it, n: p.waiting.indexOf(it) + 1, of: p.waiting.length, issues: [uid], askDate: mine && it.i.options.some(o => o.input), short: mine && it.i.options.some(o => 'shortAfter' in o),
    options: mine ? it.i.options.map(o => ({ ...o, id: String(o.number), numbers: { [uid]: o.number } })) : null };
}
export const issueSteps = steps;

// ---- the Closed tab: what people decided, one line each; what IRIS closed by itself, together by kind, day and result
export function closedOf(f) {
  const by = new Map();
  for (const i of f.issues) {
    const kind = i.status === 'closed' && KINDS.find(k => k.kpi === i.kpi && (!k.only || k.only(i)) && f.roles.includes(f.who[k.who])); if (!kind) continue;
    const decided = !!i.role || !!i.note, key = decided && !kind.together ? i.uid : [kind.id, i.closedAt.slice(0, 10), i.finding.outcome, i.note].join('|');
    const x = by.get(key) || { at: i.closedAt, kind, list: [], decided }; x.list.push(i); if (i.closedAt > x.at) x.at = i.closedAt; by.set(key, x);
  }
  return [...by.values()].sort((a, b) => b.at.localeCompare(a.at)).map(({ at, kind, list, decided }) => {
    const i = list[0], n = list.length;
    return { at, word: kind.word, problem: kind.label || part(i.record.name || ''), what: n > 1 ? `${n} ${kind.many}` : strip(i.cause) || `1 ${kind.one}`,
      how: decided ? `${i.finding.answer || ''}${i.note ? ` Comment: ${i.note.replace(/\d{4}-\d\d-\d\d/g, day)}` : ''}` : `Closed by IRIS: ${outcomeText(['notChecked', 'failed'].includes(i.finding.outcome) ? 'gone' : i.finding.outcome || 'gone')}.` };
  });
}
