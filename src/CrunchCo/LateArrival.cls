/// When late shipments from suppliers are likely to arrive: from how late the delivered ones were. A shipment that is
/// two days late and not here cannot have been one day late, so each is spread over the days still possible for it.
Class CrunchCo.LateArrival
{

/// Delivered shipments by days after the expected arrival: history(0), history(1)... Those that came early are left out.
ClassMethod History(Output history)
{
    kill history
    set rows = ##class(CrunchCo.Screens.Tasks).Run("select datediff('day', estimatedTimeOfArrival, actualTimeOfArrival) as days, count(*) as n from SC_Data.SupplyShipment where actualTimeOfArrival is not null and cancelledDateTime is null and datediff('day', estimatedTimeOfArrival, actualTimeOfArrival) >= 0 group by datediff('day', estimatedTimeOfArrival, actualTimeOfArrival)")
    while rows.%Next() { set history(rows.%Get("days")) = rows.%Get("n") }
}

/// Units by day from today, in whole units that add up to the units given when all arrive within the days asked for.
/// <var>late</var>(k) is the units k days past the expected arrival. Units later than any in the history count today.
ClassMethod Spread(ByRef late, ByRef history, size As %Integer) As %DynamicArray
{
    set out = [], k = ""
    for day = 0:1:size - 1 { set expected(day) = 0 }
    for {
        set k = $order(late(k), 1, units)
        quit:k=""
        set possible = 0, d = k - 1
        for { set d = $order(history(d), 1, n)  quit:d=""  set possible = possible + n }
        if 'possible set expected(0) = expected(0) + units continue
        set d = k - 1
        for { set d = $order(history(d), 1, n)  quit:d=""  if d - k < size set expected(d - k) = expected(d - k) + (units * n / possible) }
    }
    // whole units: round down, then give what is left to the days that lost most
    set total = 0, whole = 0
    for day = 0:1:size - 1 { set total = total + expected(day), units(day) = expected(day) \ 1, whole = whole + units(day), lost(-(expected(day) - units(day)), day) = "" }
    set left = $fnumber(total, "", 0) - whole, part = ""
    for { set part = $order(lost(part))  quit:(part="")||(left<=0)  set day = "" for { set day = $order(lost(part, day))  quit:(day="")||(left<=0)  set units(day) = units(day) + 1, left = left - 1 } }
    for day = 0:1:size - 1 { do out.%Push(units(day)) }
    return out
}

}
