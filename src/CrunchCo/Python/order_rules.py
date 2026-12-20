"""What to do with each open purchase order line: cancel, review, chase or keep. See the README, Which orders can be cancelled.

Plain Python with no IRIS calls: CrunchCo.OrderRules passes the records in and stores the answer. Days are whole numbers
counted from today, which is day 0. Nothing here is random, so the same records always give the same answer.

facts = {
  "shelf": 21, "act": 3,                                      days a store needs; the first day anyone can act
  "lots": [[part, days until expiry, units, id]],             on hand, not on hold
  "moving": [[part, day shipped, units, day due or None]],    on the way; a day due is the carrier's own new estimate
  "lines": [[id, part, "Open" or "PartialShip", ship day, units, value, placed day]],
  "plan": [[basket, first day, days, baskets]], "orders": [[basket, day placed, baskets]],
  "owed": [[basket, day to ship, baskets]],                   store orders not shipped yet
  "recipe": [[basket, part, units]], "low": {part: units},
  "road": [...], "fromAsk": [...], "early": n, "late": n      days past shipments took: on the road, and from the day asked for
}
"""
from collections import defaultdict
from fractions import Fraction
from math import ceil

LIVES = (42, 49, 56, 365)       # days new goods may keep: not recorded anywhere, so every answer must hold for all of them
RATE_DAYS, TAIL = 6, 30         # days that give the rate stores order at; days the harder case goes on after the plan
PLAN_DAYS = 30                  # a plan that ends sooner than this is not used


def quantile(values, q):
    values = sorted(values)
    return values[ceil(Fraction(q).limit_denominator(100) * len(values)) - 1]


class Rules:
    def __init__(self, facts, lives=LIVES):
        f = self.f = facts
        self.shelf, self.act, self.lives_tested = f["shelf"], f["act"], lives
        self.recipe = defaultdict(dict)
        for basket, part, units in f["recipe"]:
            self.recipe[basket][part] = units
        self.parts = sorted({p for r in self.recipe.values() for p in r})
        self.lines = defaultdict(list)
        for id, part, status, ship, units, value, placed in f["lines"]:
            self.lines[part].append({"id": id, "part": part, "status": status, "ship": ship, "units": units, "value": value, "clean": status == "Open" and ship > self.act + f["early"]})
        for part in self.lines:
            self.lines[part].sort(key=lambda l: (not l["clean"], l["ship"], l["id"]))
        self.plan_rows = defaultdict(list)
        for basket, start, days, quantity in f["plan"]:
            self.plan_rows[basket].append((start, days, quantity))
        rows = [r for b in self.plan_rows.values() for r in b]
        self.last = max((s + n - 1 for s, n, _ in rows), default=0)
        self.end = max((s + n - 1 for s, n, _ in rows if n <= 7), default=self.last)
        self._need, self._base, self._held, self._takes = {}, {}, {}, {}

    # ---- what baskets are wanted, day by day
    def planned(self, basket):
        """Baskets a day in the plan, from day 1."""
        out = defaultdict(Fraction)
        for start, days, quantity in self.plan_rows[basket]:
            for d in range(max(start, 1), start + days):
                out[d] += Fraction(str(quantity)) / days
        return out

    def rate(self, basket):
        return Fraction(sum(Fraction(str(q)) for b, placed, q in self.f["orders"] if b == basket and -RATE_DAYS < placed <= 0), RATE_DAYS)

    def baskets(self, basket, view, last=None):
        """Baskets wanted each day from day 1: view "plan", "high" (the larger of plan and recent orders, and on after the plan) or "recent"."""
        plan, rate, rows = self.planned(basket), self.rate(basket), self.plan_rows[basket]
        own = max((s + n - 1 for s, n, _ in rows), default=0)
        stop = {"plan": self.last, "high": max(self.end + TAIL, own), "recent": self.end}[view]
        after = Fraction(sum(Fraction(str(q)) for _, _, q in rows)) / sum(n for _, n, _ in rows) if rows else 0
        horizon = last or self.horizon(view)
        owed = defaultdict(int)
        for b, due, units, *_ in self.f["owed"]:
            if b == basket:
                owed[max(due, 1)] += units
        out, total, firm, before = [0], Fraction(0), 0, 0
        for d in range(1, horizon + 1):
            if d <= stop:
                total += plan[d] if view == "plan" else rate if view == "recent" else max(plan[d] if d <= own else after, rate)
            firm += owed[d]
            now = max(ceil(total), firm)
            out.append(now - before)
            before = now
        return out

    def horizon(self, view):
        return {"plan": self.last, "high": max(self.end + TAIL, self.last), "recent": self.end}[view]

    def need(self, part, view):
        if (part, view) not in self._need:
            total = [0] * (self.horizon(view) + 1)
            for basket, recipe in self.recipe.items():
                if part in recipe:
                    for d, n in enumerate(self.baskets(basket, view)):
                        total[d] += n * recipe[part]
            self._need[part, view] = total
        return self._need[part, view]

    # ---- what arrives, and when it can no longer be packed
    def arrives(self, ship, late):
        if late not in self._takes:
            self._takes[late] = quantile(self.f["fromAsk"], 0.95 if late else 0.5)
        return max(ship, 0) + self._takes[late]

    def supply(self, part, lines, life, late):
        """(first day, last day, units). A lot can be packed while more than the shelf days are left."""
        out = list(self.held(part, life, late))
        for l in lines:
            day = max(self.arrives(l["ship"], late), 1)
            out.append((day, day + life - self.shelf - 1, l["units"]))
        return sorted((b for b in out if b[1] >= b[0]), key=lambda b: (b[1], b[0], b[2]))

    def held(self, part, life, late):
        """What is on hand and on the way, worked out once for each case."""
        if (part, life, late) in self._held:
            return self._held[part, life, late]
        out = [(1, left - self.shelf - 1, units) for p, left, units, _ in self.f["lots"] if p == part]
        for p, shipped, units, due in self.f["moving"]:
            if p != part:
                continue
            longer = [t for t in self.f["road"] if t > -shipped]
            if due is not None:
                day = max(due, 1)
            elif longer:
                day = max(shipped + quantile(longer, 0.95 if late else 0.5), 1)
            else:
                continue        # longer on the road than any shipment before it: not counted until somebody finds it
            out.append((day, day + life - self.shelf - 1, units))
        self._held[part, life, late] = out
        return out

    def run(self, need, supply):
        """Day by day, soonest expiry first. Returns units waiting (added up over the days), units short at the end, the stock and the units owed each day."""
        left, owed, waiting, stock, short = [b[2] for b in supply], 0, 0, [0], [0]
        for d in range(1, len(need)):
            owed += need[d]
            can = 0
            for i, (first, last, _) in enumerate(supply):
                if first <= d <= last and left[i]:
                    if owed:
                        used = min(owed, left[i])
                        owed -= used
                        left[i] -= used
                    can += left[i]
            waiting += owed
            stock.append(can)
            short.append(owed)
        return waiting, owed, stock, short

    def waits(self, need, supply, most):
        """Units waiting and units short, as run gives them, without the stock. Stops as soon as more than <most> wait."""
        left, live, owed, waiting = [b[2] for b in supply], list(range(len(supply))), 0, 0
        for d in range(1, len(need)):
            owed += need[d]
            if not owed:
                continue
            done = False
            for i in live:
                first, last, _ = supply[i]
                if last < d or not left[i]:
                    done = True
                elif first <= d:
                    used = min(owed, left[i])
                    owed -= used
                    left[i] -= used
                    if not owed:
                        break
            if done:
                live = [i for i in live if left[i] and supply[i][1] > d]
            waiting += owed
            if waiting > most:
                break
        return waiting, owed

    def lives(self, part):
        """Each shelf life tested, raised to the life left on the component's shortest-dated lot when that is longer."""
        shortest = min((left for p, left, units, _ in self.f["lots"] if p == part and units), default=0)
        return sorted({max(life, shortest) for life in self.lives_tested})

    def cases(self, part, harder=True):
        for view in ("plan", "high") if harder else ("plan",):
            for late in (False, True) if harder else (False,):
                for life in self.lives(part):
                    yield view, late, life

    def base(self, part, case):
        if (part, case) not in self._base:
            view, late, life = case
            self._base[part, case] = self.run(self.need(part, view), self.supply(part, self.lines[part], life, late))
        return self._base[part, case]

    def harmless(self, part, lines, cases):
        """No day's need waits longer and nothing more is short than with every line in place, in each case."""
        for case in cases:
            view, late, life = case
            all_lines = self.base(part, case)
            now = self.waits(self.need(part, view), self.supply(part, lines, life, late), all_lines[0])
            if now[0] > all_lines[0] or now[1] > all_lines[1]:
                return False
        return True

    def keeps_minimum(self, part, lines):
        low = self.f["low"].get(part, 0)
        for case in self.cases(part, harder=False):
            view, late, life = case
            now, all_lines = self.run(self.need(part, view), self.supply(part, lines, life, late))[2], self.base(part, case)[2]
            if any(n < min(low, a) for n, a in zip(now[1:], all_lines[1:])):
                return False
        return True

    # ---- the answer for every line
    def drop(self, part, lines, may_go):
        """Go once through the lines, in order, and take out each one that may go."""
        gone = []
        for line in list(lines):
            rest = [l for l in lines if l is not line]
            if may_go(rest):
                lines, gone = rest, gone + [line]
        return lines, gone

    def judge(self, part):
        every, plan = list(self.cases(part)), list(self.cases(part, harder=False))
        left, out = self.lines[part], []
        steps = (("CANCEL", "never", lambda r: self.harmless(part, r, every) and self.keeps_minimum(part, r)),
                 ("REVIEW", "minimum", lambda r: self.harmless(part, r, every)),
                 ("REVIEW", "harder", lambda r: self.harmless(part, r, plan)))
        for action, reason, may_go in steps:
            left, gone = self.drop(part, left, may_go)
            out += [(l, action, reason if l["clean"] or action != "CANCEL" else "ask") for l in gone]
        for l in left:
            over = -l["ship"]
            out.append((l, "CHASE", "late") if over >= self.f["late"] or over >= 1 and self.runs_out(part) else (l, "KEEP", "needed"))
        return out

    def runs_out(self, part):
        """Is anything owed up to the day this week's order could arrive, with late deliveries and the shortest life?"""
        need, cover = self.need(part, "plan")[: self.end + 1], self.act + 7 + quantile(self.f["fromPlaced"], 0.95) - 1
        short = self.run(need, self.supply(part, self.lines[part], self.lives(part)[0], True))[3]
        return any(short[1: cover + 1])

    # ---- when nothing may be recommended
    def stopped(self):
        """{part: why}, for each component whose records cannot carry a recommendation."""
        out, orders = {}, self.f["orders"]
        week = lambda first: sum(q for _, placed, q in orders if first < placed <= first + 7)
        if week(-7) * 4 < week(-14):
            return {p: "orders" for p in self.parts}
        for basket, recipe in self.recipe.items():
            if max((s + n - 1 for s, n, q in self.plan_rows[basket] if n > 0 and q >= 0), default=0) < PLAN_DAYS:
                out.update({p: "plan" for p in recipe})
        out.update({p: "record" for p in self.f.get("unreadable", [])})
        return out

    # ---- which baskets can be packed, day by day
    def pack(self, view="plan", gone=(), hold=False, late=False, more=()):
        """Pack baskets from what is on hand and arriving, less the order lines in <gone>. Store orders due within a week come first, then the
        rest of the plan. With <hold>, a component that is short is kept for the baskets that earn most for each unit of it."""
        gone, last = set(gone), self.end
        pool = {p: [list(b) for b in self.supply(p, [l for l in self.lines[p] if l["id"] not in gone], self.lives(p)[0], late)] for p in self.parts}
        for part, day, units in more:
            pool[part].append([day, day + self.lives(part)[0] - self.shelf - 1, units])
            pool[part].sort(key=lambda b: (b[1], b[0], b[2]))
        wanted = {b: self.baskets(b, view)[: last + 1] for b in sorted(self.recipe)}
        total = {b: [sum(w[: d + 1]) for d in range(len(w))] for b, w in wanted.items()}
        scarce = [p for p in self.parts if any(self.run(self.need(p, "plan")[: last + 1], self.supply(p, self.lines[p], self.lives(p)[0], False))[3])]
        each = {b: sum(n for p, n in r.items() if p in scarce) for b, r in self.recipe.items()}
        order = sorted(self.recipe, key=lambda b: (-(self.f.get("margin", {}).get(b, 0) / each[b]) if each[b] else float("-inf"), b)) if hold else sorted(self.recipe)
        firm = sorted((due, placed, id, b, n) for b, due, n, placed, id in (o for o in self.f["owed"]))
        packed, days = defaultdict(int), []
        for d in range(1, last + 1):
            have = {p: sum(b[2] for b in pool[p] if b[0] <= d <= b[1]) for p in self.parts}

            def make(basket, n):
                n = min([n] + [have[p] // q for p, q in self.recipe[basket].items()])
                for p, q in self.recipe[basket].items():
                    use = max(n, 0) * q
                    have[p] -= use
                    for b in pool[p]:
                        if use and b[0] <= d <= b[1]:
                            took = min(use, b[2])
                            b[2] -= took
                            use -= took
                packed[basket] += max(n, 0)
                return n > 0

            firm = [o for o in firm if not (o[0] <= d + 7 and make(o[3], o[4]))]
            kept, better, today = defaultdict(int), [], {"wanted": 0, "out": 0, "held": defaultdict(int), "waiting": 0}
            for basket in order:
                recipe, lacks = self.recipe[basket], max(0, total[basket][d] - packed[basket])
                can = min([lacks] + [max(0, have[p] - kept[p]) // q for p, q in recipe.items() if kept[p]])
                make(basket, can)
                short = max(0, total[basket][d] - packed[basket])
                out = max(0, wanted[basket][d] - short)
                today["wanted"] += wanted[basket][d]
                today["out"] += out
                today["waiting"] += short
                if wanted[basket][d] > out:     # what holds it up: the component that would give the fewest baskets
                    today["held"][min(recipe, key=lambda p: (max(0, have[p] - kept[p]) // recipe[p], p)), basket] += wanted[basket][d] - out
                if hold:
                    better.append(basket)
                    for p in recipe:
                        if p in scarce:
                            kept[p] = self.ahead(p, d, [b for b in better if p in self.recipe[b]], total, packed, pool[p])
            days.append(today)
        return {"days": days, "wanted": sum(t["wanted"] for t in days), "onTime": sum(t["out"] for t in days), "packed": sum(packed.values()), "scarce": scarce, "packedBy": dict(packed)}

    def ahead(self, part, d, users, total, packed, pool):
        """The most by which the need of these baskets runs ahead of later arrivals: what has to be kept for them today."""
        worst = come = 0
        for k in range(d + 1, self.end + 1):
            come += sum(b[2] for b in pool if b[0] == k)
            worst = max(worst, sum(self.recipe[b][part] * max(0, total[b][k] - packed[b]) for b in users) - come)
        return worst

    def effect(self, part, gone):
        """What taking these order lines out does to the component in the worst case tested, how many baskets could wait for it, and how far
        the stock falls below its minimum when all goes to plan."""
        unknown = set(gone) - {l["id"] for l in self.lines[part]}
        if unknown:     # a line that is not found must not look as if it were harmless
            raise ValueError("not an open order line of %s: %s" % (part, ", ".join(sorted(unknown))))
        lines, worst, when = [l for l in self.lines[part] if l["id"] not in set(gone)], 0, None
        for case in self.cases(part):
            view, late, life = case
            now, was = self.run(self.need(part, view), self.supply(part, lines, life, late))[3], self.base(part, case)[3]
            for d, (n, w) in enumerate(zip(now, was)):
                if n - w > worst:
                    worst = n - w
                if n > w and (when is None or d < when):
                    when = d
        low, below, least, on = self.f["low"].get(part, 0), 0, None, None
        for case in self.cases(part, harder=False):
            view, late, life = case
            now, was = self.run(self.need(part, view), self.supply(part, lines, life, late))[2], self.base(part, case)[2]
            for d in range(1, len(now)):
                if min(low, was[d]) - now[d] > below:
                    below, least, on = min(low, was[d]) - now[d], now[d], d
        return {"units": worst, "baskets": ceil(worst / min(r[part] for r in self.recipe.values() if part in r)), "from": when,
                "below": below, "least": least, "on": on, "minimum": low}

    def reserve(self, part, short, days):
        """When a component stays <short> units short over the next <days> days: which planned baskets wait if it is kept for those that
        earn most for each unit of it. Store orders already placed are not held back."""
        users = sorted((b for b, r in self.recipe.items() if part in r), key=lambda b: (self.f.get("margin", {}).get(b, 0) / self.recipe[b][part], b))
        wait, keep, left = {}, [], short
        for basket in users:
            each, wanted = self.recipe[basket][part], sum(self.baskets(basket, "plan", days))
            placed = sum(n for b, due, n, *_ in self.f["owed"] if b == basket and due <= days)
            n = min(max(0, wanted - placed), ceil(left / each)) if left > 0 else 0
            if n:
                wait[basket] = n
                left -= n * each
            if wanted > n:
                keep.insert(0, basket)
        return {"keep": [b for b in keep if b not in wait], "wait": wait, "baskets": sum(wait.values()), "left": max(left, 0)}

    def advice(self):
        stopped = self.stopped()
        judged = lambda part: [(l, "KEEP", stopped[part]) for l in self.lines[part]] if part in stopped else self.judge(part)
        return [{"id": l["id"], "part": part, "action": action, "reason": reason, "units": l["units"], "value": l["value"], "ship": l["ship"], "askBy": max(self.act, l["ship"] - 3)}
                for part in self.parts for l, action, reason in judged(part)]
