// The component chart: stock that can ship, day by day from today to the end of the excess window, as IRIS projects it.
// It falls with demand and steps up on each delivery date. A square marks each date a lot becomes short-dated, with its
// units. On an excess, the dashed line is SCO's upper stock limit. The dotted vertical line is the last day the check
// looks to; the line beyond it is lighter, and a shortfall there is the plan not yet on order. The y axis is set by the days checked, so a shortfall inside them can be seen.
import { esc, num, day, dayMonth, addDays, daysBetween } from './common.js';
export function coverChart(c) {
  const W = 600, H = 222, m = { l: 48, r: 10, t: 28, b: 24 }, n = c.series.length, w = W - m.l - m.r, h = H - m.t - m.b;
  const dateOf = d => addDays(c.asOf, d), over = c.level === 'Over', k = Math.min(daysBetween(c.asOf, c.checkedTo), n - 1), win = c.series.slice(0, k + 1);
  const hi = Math.max(c.canShip, over ? c.upper : 0, ...c.series) * 1.1 || 1, loAll = Math.min(0, ...c.series), loWin = Math.min(0, ...win);
  // below zero: room to see a shortfall inside the days checked, without letting a later fall flatten the chart
  const lo = loAll < 0 ? Math.max(loAll, Math.min(loWin * 1.6, -0.3 * hi)) : 0, span = hi - lo;
  const step = [10, 20, 50, 100, 200, 250, 500, 1000, 2000, 2500, 5000, 10000].find(s => span / s <= 5) || 20000;
  const r1 = v => Math.round(v * 10) / 10, x = d => r1(m.l + d * w / (n - 1)), y = v => r1(m.t + (hi - v) / span * h), bottom = H - m.b;
  let near = `M${x(0)} ${y(c.canShip)}`, rest = '';
  for (let d = 0; d <= k; d++) near += `V${y(c.series[d])}` + (d < k ? `H${x(d + 1)}` : '');
  for (let d = k + 1; d < n; d++) rest += `H${x(d)}V${y(c.series[d])}`;
  const far = `M${x(k)} ${y(c.series[k])}${rest}`;
  let grid = ''; for (let v = Math.ceil(lo / step) * step; v <= hi; v += step) grid += `<line class="${v === 0 ? 'zero' : 'grid'}" x1="${m.l}" x2="${W - m.r}" y1="${y(v)}" y2="${y(v)}"/><text class="ax" x="${m.l - 6}" y="${y(v) + 3.5}" text-anchor="end">${num(v || 0)}</text>`;
  for (let d = 0; d < n; d += 7) grid += `<line class="tick" x1="${x(d)}" x2="${x(d)}" y1="${bottom}" y2="${bottom + 4}"/><text class="ax" x="${x(d)}" y="${H - 7}" text-anchor="${d === 0 ? 'start' : 'middle'}">${dayMonth(dateOf(d))}</text>`;
  let lastX = -99, lastUp = 0;
  const marks = c.shortDated.map(({ date, units }) => { const d = daysBetween(c.asOf, date), prev = d ? c.series[d - 1] : c.canShip, px = x(d), py = y(Math.max(prev, c.series[d]));
    const up = px - lastX < 36 ? lastUp + 11 : 0; lastX = px; lastUp = up;
    return `<rect class="sd" x="${px - 3}" y="${py - 3}" width="6" height="6"/><text class="sdl" x="${Math.min(px, W - m.r - 14)}" y="${py - 7 - up}" text-anchor="middle">${num(units)}</text>`; }).join('');
  const below = loAll < 0, at = c.series[k], end = c.series.at(-1), dip = at >= 0 && loWin < 0 ? win.indexOf(loWin) : -1;
  const checked = `checked to ${day(c.checkedTo)}: ${at < 0 ? num(-at) + ' units short' : num(at) + ' units can ship'}`;
  const drawing = `<svg class="cov" viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(`${c.name}: stock that can ship, ${day(c.asOf)} to ${day(c.to)}. ${num(c.canShip)} units now. ${checked}. ${end < 0 ? num(-end) + ' units short' : num(end) + ' units'} on ${day(c.to)}${over ? `. SCO upper stock limit ${num(c.upper)}` : ''}.`)}">` +
    `<defs><clipPath id="plot"><rect x="${m.l}" y="${m.t - 2}" width="${w + 2}" height="${h + 2}"/></clipPath><clipPath id="under"><rect x="${m.l}" y="${y(0)}" width="${w + 2}" height="${Math.max(0, bottom - y(0))}"/></clipPath></defs>` +
    grid + `<text class="ax" x="${m.l - 6}" y="11" text-anchor="end">units</text>${over ? `<line class="thr" x1="${m.l}" x2="${W - m.r}" y1="${y(c.upper)}" y2="${y(c.upper)}"/>` : ''}` +
    (below ? `<path class="neg" d="${near}${rest}V${y(0)}H${x(0)}Z" clip-path="url(#under)"/>` : '') +
    `<path class="st far" d="${far}" clip-path="url(#plot)"/><path class="st" d="${near}"/>` + (below ? `<path class="st low" d="${near}" clip-path="url(#under)"/>` : '') + marks +
    `<line class="chkl" x1="${x(k)}" x2="${x(k)}" y1="16" y2="${bottom}"/><text class="${at < 0 ? 'neglab' : 'chkt'}" x="${over ? x(k) - 5 : x(k) + 5}" y="11"${over ? ' text-anchor="end"' : ''}>${checked}</text>` +
    (over ? '' : `<text class="ax" x="${W - m.r}" y="11" text-anchor="end">after the days checked</text>`) +
    (dip >= 0 ? `<rect class="dip" x="${x(dip) - 1}" y="${y(0) - 2}" width="5" height="5"/><text class="neglab" x="${x(dip + 1) + 8}" y="${y(0) - 6}">${num(-loWin)} units short on ${day(dateOf(dip))}</text>` : '') +
    (!over && end < 0 ? `<text class="neglab" x="${W - m.r - 4}" y="${bottom - 6}" text-anchor="end">by ${day(c.to)}, ${num(-end)} units of the plan not on order yet</text>` : '') + '</svg>';
  return `<figure class="covfig">${drawing}` +
    `<div class="covkey"><span><i class="k-st"></i>stock that can ship</span>${c.shortDated.length ? '<span><i class="k-sd"></i>lot becomes short-dated, with its units</span>' : ''}${over ? `<span><i class="k-thr"></i>SCO upper stock limit, ${num(c.upper)}</span>` : ''}${below ? '<span><i class="k-neg"></i>short</span>' : ''}</div></figure>`;
}
