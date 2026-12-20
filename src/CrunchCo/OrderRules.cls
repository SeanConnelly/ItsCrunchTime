Include %occStatus

/// Which open purchase order lines can be cancelled, and which baskets can be packed. The rules are in Python
/// (Python/order_rules.py, described in the README, Which orders can be cancelled; Python/sco_records.py reads SCO's records for them). This
/// class runs them with Embedded Python and keeps their answers in <class>CrunchCo.OrderAdvice</class> and <class>CrunchCo.BasketOutlook</class>.
Class CrunchCo.OrderRules
{

/// Let Embedded Python find the rules, order_rules.py.
ClassMethod Find() [ Language = python ]
{
    import sys, iris
    folder = iris.cls("CrunchCo.Setup").Folder("CrunchCo/Python")
    if folder not in sys.path:
        sys.path.insert(0, folder)
}

/// Work everything out again. When that fails there is no advice: no order is cancelled on old figures.
ClassMethod Refresh() As %Status
{
    try { set sc = ..Write() } catch error { set sc = error.AsStatus() }
    if $$$ISERR(sc) {
        &sql(delete from CrunchCo.OrderAdvice)
        if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
        &sql(delete from CrunchCo.BasketOutlook)
        if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    }
    return sc
}

/// Only the rows that change are written, so a reader never finds the table empty.
ClassMethod Write() As %Status [ Language = python ]
{
    import iris, json
    iris.cls("CrunchCo.OrderRules").Find()
    import sco_records
    rules = sco_records.rules()
    was = {r[0]: [r[1], r[2], r[3], int(r[4]), round(float(r[5]), 2), r[6]] for r in iris.sql.exec("select LineId, Component, Action, Reason, Units, Value, AskBy from CrunchCo.OrderAdvice")}
    date = lambda days: iris.cls("CrunchCo.Clock").Date(days)
    for a in rules.advice():
        now = [a["part"], a["action"], a["reason"].upper(), a["units"], round(a["value"], 2), date(a["askBy"])]
        if was.pop(a["id"], None) != now:
            iris.sql.exec("insert or update into CrunchCo.OrderAdvice (LineId, Component, Action, Reason, Units, Value, AskBy) values (?, ?, ?, ?, ?, ?, ?)", a["id"], *now)
    for line in was:
        iris.sql.exec("delete from CrunchCo.OrderAdvice where LineId = ?", line)
    for view in ("plan", "recent"):
        for hold in (False, True):
            o = rules.pack(view, hold=hold)
            days = [{"date": date(d + 1), "wanted": t["wanted"], "out": t["out"], "waiting": t["waiting"], "held": [{"component": p, "basket": b, "baskets": n} for (p, b), n in sorted(t["held"].items())]} for d, t in enumerate(o["days"])]
            sc = iris.cls("CrunchCo.OrderRules").Keep(view + ("-hold" if hold else ""), json.dumps({"days": days, "wanted": o["wanted"], "onTime": o["onTime"], "packed": o["packed"], "scarce": o["scarce"], "stopped": rules.stopped()}))
            if sc != 1:
                return sc
    return 1
}

/// Store an outlook.
ClassMethod Keep(name As %String, body As %String) As %Status
{
    set outlook = ##class(CrunchCo.BasketOutlook).ByNameOpen(name, , .sc)
    if '$isobject(outlook) set outlook = ##class(CrunchCo.BasketOutlook).%New(), outlook.Name = name
    do outlook.Body.Clear()
    do outlook.Body.Write(body)
    return outlook.%Save()
}

/// What cancelling order lines of a component does in the hardest case tested: {units, baskets, from}, the units it is
/// more short, the baskets that could wait for them, and from when; and {below, least, on, minimum}, how far stock falls below
/// its minimum when all goes to plan. <var>lines</var> is a JSON list of the lines.
ClassMethod Effect(productId As %String, lines As %String) As %String [ Language = python ]
{
    import iris, json
    iris.cls("CrunchCo.OrderRules").Find()
    import sco_records
    out = sco_records.rules().effect(productId, json.loads(lines))
    for day in ("from", "on"):
        out[day] = iris.cls("CrunchCo.Clock").Date(out[day]) if out[day] else ""
    return json.dumps(out)
}

/// A component stays short: which planned baskets wait if it is kept for the baskets that earn most for each unit of it.
/// {keep: the baskets it is kept for, wait: {basket: baskets}, baskets: all that wait, left: units still not found}
ClassMethod Reserve(productId As %String, short As %Integer, days As %Integer) As %String [ Language = python ]
{
    import iris, json
    iris.cls("CrunchCo.OrderRules").Find()
    import sco_records
    return json.dumps(sco_records.rules().reserve(productId, int(short), int(days)))
}

/// Why nothing is recommended for a component: plan, orders or record, or "" when something can be.
ClassMethod Stopped(productId As %String) As %String
{
    set outlook = ##class(CrunchCo.BasketOutlook).Read("plan")
    return $select($isobject(outlook): outlook.stopped.%Get(productId), 1: "record")
}

}
