/// A component day by day: stock that can ship, deliveries, the need, and stock that becomes short-dated.
/// <p>The Component cover cube, both Scenario Analysis templates and the chart all use <method>Run</method>, so an
/// issue, its options and the chart give the same figures. Scenario Analysis passes its snapshot; every read then
/// goes through the copy of the data.</p>
/// <p>SCO's own projection (SC.Core.Tasks.PredictInventory) reads the live tables only, so it cannot
/// project a snapshot of Scenario Analysis.</p>
Class CrunchCo.Projection
{

/// Project component <var>productId</var> over <var>days</var> days, counting today.
/// <var>moved</var> asks "what if": {"shipment" or "line": uid, "date": the day it arrives instead}.
/// Returns:
/// <ul>
/// <li>days: one object per day {date, stock, need, deliveries, leaving}; stock is at the end of the day and is
/// negative by the units short;</li>
/// <li>canShip, inTransit, onOrder: supply today, whenever it arrives; leaving: units that become short-dated;</li>
/// <li>need: units needed over all days;</li>
/// <li>lowest, lowestDate: the lowest stock and its day; firstShort: the first day below zero, or "";</li>
/// <li>basis: what is short on that first day, "orders" or "plan";</li>
/// <li>short, basketsShort: units and baskets short at the lowest point. For orders, the fewest baskets that have
/// to wait; for the plan, by the average units in a basket;</li>
/// <li>baskets: what needs the component over the days, by basket: {basket: quantity}, for the basis of the shortage.</li>
/// </ul>
ClassMethod Run(productId As %String, days As %Integer, snapshot = "", moved As %DynamicObject = {{}}) As %DynamicObject
{
    set last = days - 1
    set out = {"productId":(productId), "days":[], "canShip":0, "inTransit":0, "onOrder":0, "leaving":0, "need":0, "lowest":"", "lowestDate":"", "firstShort":"", "basis":"", "baskets":{}}
    do ..ReadLots(productId, snapshot, .lots, out)
    do ..ReadDeliveries(productId, snapshot, moved, .deliveries, out)
    do ..ReadNeed(productId, snapshot, last, .need, .basis, .perBasket, .mix)
    // received: units delivered during the projection, whose expiry is not known yet. owed: units not found so far.
    set (received, owed) = 0
    for day = 0:1:last {
        set leaving = ..TakeShortDated(.lots, day), wanted = $get(need(day), 0)
        set received = received + $get(deliveries(day), 0)
        set owed = ..TakeOldest(.lots, owed + wanted)
        set used = $select(owed > received: received, 1: owed)
        set received = received - used, owed = owed - used
        set stock = ..Whole(..Left(.lots) + received - owed), date = ##class(CrunchCo.Clock).Date(day)
        do out.days.%Push({"date":(date), "stock":(stock), "need":(..Whole(wanted)), "deliveries":(+$get(deliveries(day))), "leaving":(..Whole(leaving))})
        set out.need = out.need + wanted, out.leaving = out.leaving + leaving
        if (out.lowest = "") || (stock < out.lowest) set out.lowest = stock, out.lowestDate = date
        if (stock < 0) && (out.firstShort = "") set out.firstShort = date, out.basis = basis(day)
    }
    set out.need = ..Whole(out.need), out.leaving = ..Whole(out.leaving)
    set out.short = $select(out.lowest < 0: -out.lowest, 1: 0)
    set out.basketsShort = $select(out.short: $system.SQL.Functions.CEILING(out.short / perBasket(out.basis)), 1: 0)
    if out.basis = "" return out
    set basket = ""
    for {
        set basket = $order(mix(out.basis, basket), 1, quantity)
        quit:basket=""
        do out.baskets.%Set(basket, +quantity)
    }
    return out
}

/// Sales of the baskets a run is short of, at the average store price of the baskets that need the component, each
/// weighted by how many are wanted.
ClassMethod SalesShort(run As %DynamicObject) As %Numeric
{
    set (quantity, value) = 0, baskets = run.baskets.%GetIterator()
    while baskets.%GetNext(.basket, .wanted) { set quantity = quantity + wanted, value = value + (wanted * ##class(CrunchCo.Facts).BasketPrice(basket)) }
    return $select(quantity: run.basketsShort * value / quantity, 1: 0)
}

/// Short: it does not cover orders and the plan in the shortage window. Over: at least one open order line can be cancelled
/// (<class>CrunchCo.OrderAdvice</class>). Else Covered. NotUsed: in no basket's bill of materials.
ClassMethod Level(productId As %String) As %String
{
    if '..IsUsed(productId) return "NotUsed"
    if ..Run(productId, ##class(CrunchCo.Settings).Get("ShortageWindowDays")).short return "Short"
    return $select(##class(CrunchCo.OrderAdvice).Units(productId, "CANCEL"): "Over", 1: "Covered")
}

/// The first day after which a run is never short again, or "" when it is short on its last day.
ClassMethod CoveredOn(run As %DynamicObject) As %String
{
    set from = "", days = run.days.%GetIterator()
    while days.%GetNext(, .day) {
        if day.stock < 0 { set from = "" } elseif from = "" { set from = day.date }
    }
    return from
}

/// Would a new date make the component shorter than it is now, inside the shortage window? Compares the units short,
/// added up over the days.
ClassMethod MakesShorter(productId As %String, moved As %DynamicObject) As %Boolean
{
    set days = ##class(CrunchCo.Settings).Get("ShortageWindowDays")
    return ..UnitDaysShort(..Run(productId, days, , moved)) > ..UnitDaysShort(..Run(productId, days))
}

ClassMethod UnitDaysShort(run As %DynamicObject) As %Integer [ Private ]
{
    set short = 0, days = run.days.%GetIterator()
    while days.%GetNext(, .day) { set:day.stock<0 short = short - day.stock }
    return short
}

/// Is the product a component of a basket?
ClassMethod IsUsed(productId As %String) As %Boolean
{
    set rows = ..Query("", "select top 1 1 as yes from SC_Data.BOM where itemId = ?", productId)
    return rows.%Next()
}

/// Lots that can ship, by the day each becomes short-dated: lots(day, uid) = units.
ClassMethod ReadLots(productId As %String, snapshot, Output lots, out As %DynamicObject) [ Private ]
{
    set shelf = ##class(CrunchCo.Settings).Get("ShelfDays")
    set rows = ..Query(snapshot, "select uid, quantity, expirationDate, status from SC_Data.ProductInventory where productId = ? and quantity > 0 and expirationDate is not null", productId)
    while rows.%Next() {
        set leavesOn = ##class(CrunchCo.Clock).DaysTo(rows.%Get("expirationDate")) - shelf
        if (leavesOn <= 0) || ($zconvert(rows.%Get("status"), "U") = "HOLD") continue
        set lots(leavesOn, rows.%Get("uid")) = rows.%Get("quantity"), out.canShip = out.canShip + rows.%Get("quantity")
    }
}

/// Units in transit and on order, by the day they can be used: deliveries(day) = units.
ClassMethod ReadDeliveries(productId As %String, snapshot, moved As %DynamicObject, Output deliveries, out As %DynamicObject) [ Private ]
{
    set rows = ..Query(snapshot, "select s.uid as shipment, isnull(s.updatedEta, s.estimatedTimeOfArrival) as due, l.quantityShipped as units from SC_Data.SupplyShipmentLine l join SC_Data.SupplyShipment s on s.uid = l.supplyShipmentId where l.productId = ? and s.actualTimeOfArrival is null and s.cancelledDateTime is null", productId)
    while rows.%Next() {
        set day = ..UsableOn($select(moved.shipment = rows.%Get("shipment"): moved.date, 1: rows.%Get("due"))), deliveries(day) = $get(deliveries(day)) + rows.%Get("units")
        set out.inTransit = out.inTransit + rows.%Get("units")
    }
    // summed here: grouping by an identifier in SQL returns it in upper case
    set rows = ..Query(snapshot, "select purchaseOrderLineId as line, quantityShipped as units from SC_Data.SupplyShipmentLine where productId = ?", productId)
    while rows.%Next() { set shipped(rows.%Get("line")) = $get(shipped(rows.%Get("line"))) + rows.%Get("units") }
    set rows = ..Query(snapshot, "select l.uid as line, l.quantity as units, isnull(l.requestedDeliveryDate, o.requestedDeliveryDate) as due from SC_Data.PurchaseOrderLine l join SC_Data.PurchaseOrder o on o.uid = l.purchaseOrderId where l.productId = ? and o.orderStatus in (?, ?) and (l.status is null or l.status <> ?)", productId, "OPEN", "PARTIALSHIP", "CANCELLED")
    while rows.%Next() {
        set toShip = rows.%Get("units") - $get(shipped(rows.%Get("line")), 0)
        if toShip <= 0 continue
        set day = ..UsableOn($select(moved.line = rows.%Get("line"): moved.date, 1: rows.%Get("due"))), deliveries(day) = $get(deliveries(day)) + toShip, out.onOrder = out.onOrder + toShip
    }
}

/// The day a delivery counts: the day it is due, and tomorrow at the earliest, because goods due today or before
/// have still to be received. A delivery with no date is not counted on any day.
ClassMethod UsableOn(due As %String) As %Integer [ Private ]
{
    set days = ##class(CrunchCo.Clock).DaysTo(due)
    if days = "" return "none"
    return $select(days < 1: 1, 1: days)
}

/// The need, day by day: the larger of the units in store orders to ship that day and the demand plan for the day.
/// Never both, because the plan is the forecast of the same orders. Orders past their date count today.
ClassMethod ReadNeed(productId As %String, snapshot, last As %Integer, Output need, Output basis, Output perBasket, Output baskets) [ Private ]
{
    set rows = ..Query(snapshot, "select productId as basket, quantity as units from SC_Data.BOM where itemId = ?", productId)
    set (baskets, units, perBasket("orders")) = 0
    while rows.%Next() { set recipe(rows.%Get("basket")) = rows.%Get("units"), baskets = baskets + 1, units = units + rows.%Get("units") }
    set perBasket("plan") = $select(baskets: units / baskets, 1: 1)
    set basket = ""
    for {
        set basket = $order(recipe(basket), 1, each)
        quit:basket=""
        set rows = ..Query(snapshot, "select startDate, timeFrameDays, DailyDemand from SC_Data.DemandPlan where productId = ?", basket)
        while rows.%Next() {
            set from = ##class(CrunchCo.Clock).DaysTo(rows.%Get("startDate")), to = from + rows.%Get("timeFrameDays") - 1
            for day = $select(from < 0: 0, 1: from):1:$select(to > last: last, 1: to) { set need(day) = $get(need(day)) + (rows.%Get("DailyDemand") * each), baskets("plan", basket) = $get(baskets("plan", basket)) + rows.%Get("DailyDemand") }
        }
        set rows = ..Query(snapshot, "select l.quantity - isnull((select sum(s.quantityShipped) from SC_Data.SalesShipmentLine s where s.salesOrderLineId = l.uid), 0) as toShip, o.committedShipDate as due from SC_Data.SalesOrderLine l join SC_Data.SalesOrder o on o.uid = l.salesOrderId where l.productId = ? and o.orderStatus in (?, ?)", basket, "OPEN", "PARTIALSHIP")
        while rows.%Next() {
            set day = ##class(CrunchCo.Clock).DaysTo(rows.%Get("due"))
            if (rows.%Get("toShip") <= 0) || (day = "") continue
            set:day<0 day = 0
            if each > perBasket("orders") set perBasket("orders") = each
            set orders(day) = $get(orders(day)) + (rows.%Get("toShip") * each)
            if day <= last set baskets("orders", basket) = $get(baskets("orders", basket)) + rows.%Get("toShip")
        }
    }
    for day = 0:1:last {
        set basis(day) = $select($get(orders(day)) > $get(need(day)): "orders", 1: "plan")
        if basis(day) = "orders" set need(day) = orders(day)
    }
}

/// Remove the lots that become short-dated on or before a day. Returns their units.
ClassMethod TakeShortDated(ByRef lots, day As %Integer) As %Numeric [ Private ]
{
    set units = 0, on = ""
    for {
        set on = $order(lots(on))
        quit:(on="")||(on>day)
        set uid = ""
        for { set uid = $order(lots(on, uid), 1, left) quit:uid=""  set units = units + left }
        kill lots(on)
    }
    return units
}

/// Use units from the lots, oldest first. Returns the units the lots could not give.
ClassMethod TakeOldest(ByRef lots, units As %Numeric) As %Numeric [ Private ]
{
    set on = ""
    for {
        set on = $order(lots(on))
        quit:(on="")||(units=0)
        set uid = ""
        for {
            set uid = $order(lots(on, uid), 1, left)
            quit:(uid="")||(units=0)
            set taken = $select(left < units: left, 1: units)
            set lots(on, uid) = left - taken, units = units - taken
        }
    }
    return units
}

/// Units left in all lots.
ClassMethod Left(ByRef lots) As %Numeric [ Private ]
{
    set units = 0, on = ""
    for {
        set on = $order(lots(on))
        quit:on=""
        set uid = ""
        for { set uid = $order(lots(on, uid), 1, left) quit:uid=""  set units = units + left }
    }
    return units
}

ClassMethod Whole(units As %Numeric) As %Integer [ Private ]
{
    return +$fnumber(units, "", 0)
}

/// Run a query on Scenario Analysis' copy of the data, or on the live tables when no snapshot is given.
ClassMethod Query(snapshot, sql As %String, args...) As %SQL.StatementResult
{
    if '$isobject(snapshot) {
        set rows = ##class(%SQL.Statement).%ExecDirect(, sql, args...)
    } else {
        set list = []
        for i = 1:1:$get(args) { do list.%Push(args(i)) }
        set rows = snapshot.Query(sql, list)
    }
    if rows.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$SQLCode, rows.%SQLCODE, rows.%Message))
    return rows
}

}
