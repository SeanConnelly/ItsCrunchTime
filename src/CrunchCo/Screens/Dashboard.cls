Include %occStatus

/// The figures on the Dashboard. Supplier on-time and shipped first time are KPIs of the solution, read with SCO's own
/// query for them; the others are counts over the records.
Class CrunchCo.Screens.Dashboard
{

ClassMethod Read() As %DynamicObject
{
    set out = ##class(CrunchCo.Screens.Tasks).Frame()
    do ..Inbound(out), ..Stock(out), ..Packing(out), ..Outbound(out)
    set out.humidity = {"limit":(##class(CrunchCo.Spells).Limit(##class(CrunchCo.Spells).Location()).limit), "days":(##class(CrunchCo.Screens.Records).Humidity(##class(CrunchCo.Spells).Location()))}
    return out
}

ClassMethod Inbound(out As %DynamicObject) [ Private ]
{
    set today = ##class(CrunchCo.Clock).Date(), limit = ##class(CrunchCo.Clock).Date(-##class(CrunchCo.Settings).Get("ToleranceDays"))
    // order lines: units not yet shipped
    set out.onOrder = {"units":0, "late":0, "lateForShort":0, "pastFirst":0, "newDate":0}, short = {}
    set out.arriving = []
    for day = 0:1:6 { do out.arriving.%Push({"date":(##class(CrunchCo.Clock).Date(day)), "transit":0, "late":0}) }
    set parts = ##class(CrunchCo.Screens.Tasks).Run("select distinct %EXACT(itemId) as id from SC_Data.BOM"), out.short = [], out.over = []
    while parts.%Next() {
        set id = parts.%Get("id"), level = ##class(CrunchCo.Projection).Level(id)
        if level = "Over" do out.over.%Push(id)
        if level '= "Short" continue
        set run = ##class(CrunchCo.Projection).Run(id, ##class(CrunchCo.Settings).Get("ShortageWindowDays"))
        do short.%Set(id, 1), out.short.%Push({"component":(id), "name":(##class(CrunchCo.Facts).Name(id)), "baskets":(run.basketsShort), "basis":(run.basis), "date":($select(run.basis = "orders": run.firstShort, 1: run.lowestDate))})
    }
    set lines = ##class(CrunchCo.Screens.Tasks).Run("select l.productId, l.quantity - isnull((select sum(s.quantityShipped) from SC_Data.SupplyShipmentLine s where s.purchaseOrderLineId = l.uid), 0) as units, isnull(l.requestedShipDate, o.requestedShipDate) as shipBy, f.shipBy as firstShipBy from SC_Data.PurchaseOrderLine l join SC_Data.PurchaseOrder o on o.uid = l.purchaseOrderId left join CrunchCo.FirstDate f on f.lineId = l.uid where o.orderStatus in (?, ?) and (l.status is null or l.status <> ?)", "OPEN", "PARTIALSHIP", "CANCELLED")
    while lines.%Next() {
        set units = lines.%Get("units")
        if units <= 0 continue
        set out.onOrder.units = out.onOrder.units + units
        if limit ] $extract(lines.%Get("shipBy"), 1, 10) set out.onOrder.late = out.onOrder.late + 1 if short.%IsDefined(lines.%Get("productId")) set out.onOrder.lateForShort = out.onOrder.lateForShort + 1
        // against the date first asked for, also when the supplier has given a new one
        set first = $extract($select(lines.%Get("firstShipBy") '= "": lines.%Get("firstShipBy"), 1: lines.%Get("shipBy")), 1, 10)
        if today ] first set out.onOrder.pastFirst = out.onOrder.pastFirst + 1 if lines.%Get("firstShipBy") '= "" set out.onOrder.newDate = out.onOrder.newDate + 1
    }
    set out.inTransit = ..Shipments("SupplyShipment", .late, out.arriving, .lateUnits)
    // late shipments on the days they are likely to arrive
    do ##class(CrunchCo.LateArrival).History(.history)
    set spread = ##class(CrunchCo.LateArrival).Spread(.lateUnits, .history, out.arriving.%Size())
    for day = 0:1:out.arriving.%Size() - 1 { do out.arriving.%Get(day).%Set("late", spread.%Get(day)) }
    set out.suppliers = [], suppliers = ##class(CrunchCo.Screens.Tasks).Run("select uid, name from SC_Data.Supplier order by name")
    while suppliers.%Next() {
        do out.suppliers.%Push({"name":(suppliers.%Get("name")), "percent":(..Kpi("CCSupplierOnTime", "supplier", suppliers.%Get("name")).percent), "pastExpected":(+$get(late(suppliers.%Get("uid"))))})
    }
}

ClassMethod Stock(out As %DynamicObject) [ Private ]
{
    set out.stock = {"total":0, "canShip":0, "shortDated":0, "expiredLots":0, "leavingLots":0, "leavingUnits":0}, stock = out.stock
    set lots = ##class(CrunchCo.Screens.Tasks).Run("select i.quantity, i.expirationDate, i.status from SC_Data.ProductInventory i where i.quantity > 0")
    while lots.%Next() {
        set units = lots.%Get("quantity"), level = ##class(CrunchCo.Levels).Lot(units, lots.%Get("expirationDate"), lots.%Get("status"))
        set stock.total = stock.total + units
        if (level = "Good") || (level = "LeavesThisWeek") set stock.canShip = stock.canShip + units
        if level = "ShortDated" set stock.shortDated = stock.shortDated + units
        if level = "Expired" set stock.expiredLots = stock.expiredLots + 1
        if level = "LeavesThisWeek" set stock.leavingLots = stock.leavingLots + 1, stock.leavingUnits = stock.leavingUnits + units
    }
    set stock.shipFrom = ##class(CrunchCo.Clock).Date(##class(CrunchCo.Settings).Get("ShelfDays") + 1)
    set out.nextLots = [], parts = ##class(CrunchCo.Screens.Tasks).Run("select distinct %EXACT(itemId) as id from SC_Data.BOM")
    while parts.%Next() {
        set next = ##class(CrunchCo.NextLot).For(parts.%Get("id"))
        if $isobject(next.lot) set sorted(next.lot.expiryDate, parts.%Get("id")) = next.lot.quantity
    }
    set expires = ""
    for {
        set expires = $order(sorted(expires))
        quit:(expires="")||(out.nextLots.%Size()=4)
        set id = ""
        for {
            set id = $order(sorted(expires, id), 1, units)
            quit:(id="")||(out.nextLots.%Size()=4)
            do out.nextLots.%Push({"component":(id), "name":(##class(CrunchCo.Facts).Name(id)), "units":(units), "shipBy":($zdate($zdateh(expires, 3) - ##class(CrunchCo.Settings).Get("ShelfDays") - 1, 3))})
        }
    }
}

/// Store orders not yet packed. Ready to pack: in order of ship date, only whole order lines whose every component is in
/// stock that can ship; a line that has to wait takes nothing.
ClassMethod Packing(out As %DynamicObject) [ Private ]
{
    set today = ##class(CrunchCo.Clock).Date(), limit = ##class(CrunchCo.Clock).Date(-##class(CrunchCo.Settings).Get("ToleranceDays")), week = ##class(CrunchCo.Clock).Date(6), window = ##class(CrunchCo.Settings).Get("ShortageWindowDays")
    set bom = ##class(CrunchCo.Screens.Tasks).Run("select productId, itemId, quantity from SC_Data.BOM")
    while bom.%Next() { set kit(bom.%Get("productId"), bom.%Get("itemId")) = bom.%Get("quantity"), free(bom.%Get("itemId")) = 0 }
    set id = ""
    for { set id = $order(free(id))  quit:id=""  set run(id) = ##class(CrunchCo.Projection).Run(id, window), free(id) = run(id).canShip }
    set out.toPack = {"baskets":0, "dueSoon":0, "dueBy":(week), "late":0, "lateLines":0, "ready":0, "waiting":0, "waitingFor":[], "short":0, "shortOf":[], "delivered":0}, pack = out.toPack
    set lines = ##class(CrunchCo.Screens.Tasks).Run("select l.productId, o.uid as orderId, o.customerId, o.committedShipDate as due, l.quantity - isnull((select sum(s.quantityShipped) from SC_Data.SalesShipmentLine s where s.salesOrderLineId = l.uid), 0) as units from SC_Data.SalesOrderLine l join SC_Data.SalesOrder o on o.uid = l.salesOrderId where o.orderStatus in (?, ?) order by o.committedShipDate, l.uid", "OPEN", "PARTIALSHIP")
    while lines.%Next() {
        set units = lines.%Get("units"), due = $extract(lines.%Get("due"), 1, 10), basket = lines.%Get("productId")
        if units <= 0 continue
        set pack.baskets = pack.baskets + units, day = $zdateh(due, 3) - ##class(CrunchCo.Clock).Today() set:day<0 day = 0
        set wanted(day, basket) = $get(wanted(day, basket)) + units
        if today ] due set pack.late = pack.late + units, lateOrder(lines.%Get("customerId"), lines.%Get("orderId")) = (limit ] due)
        if limit ] due set pack.lateLines = pack.lateLines + 1
        if due ] week continue
        set pack.dueSoon = pack.dueSoon + units, part = "", missing = 0
        for { set part = $order(kit(basket, part), 1, each)  quit:part=""  if free(part) < (each * units) set missing = 1, waits(part) = "" }
        if missing {
            // short when a missing component is short on the day the line is due, even with the deliveries on the way
            set pack.waiting = pack.waiting + units, short = 0, part = ""
            for { set part = $order(waits(part))  quit:part=""  if $data(kit(basket, part)) && (free(part) < (kit(basket, part) * units)) && (day < window) && (run(part).days.%Get(day).stock < 0) set short = 1, shortOf(part) = "" }
            if short { set pack.short = pack.short + units } else { set pack.delivered = pack.delivered + units }
            continue
        }
        set pack.ready = pack.ready + units
        for { set part = $order(kit(basket, part), 1, each)  quit:part=""  set free(part) = free(part) - (each * units) }
    }
    set id = ""
    for { set id = $order(waits(id))  quit:id=""  do pack.waitingFor.%Push(##class(CrunchCo.Facts).Name(id)) }
    for { set id = $order(shortOf(id))  quit:id=""  do pack.shortOf.%Push(##class(CrunchCo.Facts).Name(id)) }
    // the packing plan: each day's baskets, less those a component runs out for on that day
    set plan = ##class(CrunchCo.Screens.Tasks).Run("select productId, startDate, timeFrameDays, DailyDemand as perDay from SC_Data.DemandPlan")
    while plan.%Next() {
        set from = $zdateh($extract(plan.%Get("startDate"), 1, 10), 3) - ##class(CrunchCo.Clock).Today()
        for day = $select(from < 0: 0, 1: from):1:from + plan.%Get("timeFrameDays") - 1 { quit:day'<window  set planned(day, plan.%Get("productId")) = $get(planned(day, plan.%Get("productId"))) + plan.%Get("perDay") }
    }
    set out.packingPlan = []
    for day = 0:1:window - 1 {
        set total = 0, basket = ""
        for { set basket = $order(kit(basket))  quit:basket=""  set a = $get(wanted(day, basket), 0), b = $get(planned(day, basket), 0), total = total + $select(a > b: a, 1: b) }
        set held = 0, id = ""
        for {
            set id = $order(run(id))
            quit:id=""
            set now = run(id).days.%Get(day).stock, before = $select(day: run(id).days.%Get(day - 1).stock, 1: 0), more = $select(now < 0: -now, 1: 0) - $select(before < 0: -before, 1: 0)
            if run(id).short set more = more * run(id).basketsShort / run(id).short
            if more > held set held = more
        }
        do out.packingPlan.%Push({"date":(##class(CrunchCo.Clock).Date(day)), "baskets":(+$fnumber($select(held > total: 0, 1: total - held), "", 0))})
    }
    // late orders by store
    set out.lateOrders = {"total":0, "overdue":0, "stores":[]}, store = ""
    for {
        set store = $order(lateOrder(store))
        quit:store=""
        set (n, overdue) = 0, order = ""
        for { set order = $order(lateOrder(store, order), 1, isOverdue)  quit:order=""  set n = n + 1, overdue = overdue + isOverdue }
        set out.lateOrders.total = out.lateOrders.total + n, out.lateOrders.overdue = out.lateOrders.overdue + overdue, byCount(-n, store) = overdue
    }
    set n = ""
    for { set n = $order(byCount(n))  quit:n=""  set store = "" for { set store = $order(byCount(n, store), 1, overdue)  quit:store=""  do out.lateOrders.stores.%Push({"name":(##class(CrunchCo.Facts).Value("Customer", store, "name")), "late":(-n), "overdue":(overdue)}) } }
}

ClassMethod Outbound(out As %DynamicObject) [ Private ]
{
    set out.outbound = ..Shipments("SalesShipment")
    set first = ..Kpi("CCFirstTime"), out.firstTime = {"percent":(first.percent), "lines":(first.base), "second":(first.base - first.value)}
    // revenue: the value of store order lines, shipped and to ship
    set out.revenue = ##class(CrunchCo.Screens.Tasks).List("select min(%EXACT(p.name)) as name, sum(case when o.orderStatus in ('OPEN', 'PARTIALSHIP') and l.quantity > isnull((select sum(s.quantityShipped) from SC_Data.SalesShipmentLine s where s.salesOrderLineId = l.uid), 0) then 0 else l.value end) as shipped, sum(case when o.orderStatus in ('OPEN', 'PARTIALSHIP') and l.quantity > isnull((select sum(s.quantityShipped) from SC_Data.SalesShipmentLine s where s.salesOrderLineId = l.uid), 0) then l.value else 0 end) as toShip from SC_Data.SalesOrderLine l join SC_Data.SalesOrder o on o.uid = l.salesOrderId join SC_Data.Product p on p.uid = l.productId group by l.productId order by 2 desc")
}

/// Shipments in transit, inbound (SupplyShipment) or to stores (SalesShipment): {shipments, units, pastPromise, pastExpected,
/// pastLimit}. Expected is the carrier's new date when there is one, else the date SCO holds. <var>late</var> gets the
/// number past it by supplier. The units expected are added to the days given, and <var>lateUnits</var>(days late) gets
/// the units of those that are late, but not past the limit: those are issues, not work for the dock.
ClassMethod Shipments(table As %String, Output late, days As %DynamicArray = "", Output lateUnits) As %DynamicObject
{
    set out = {"shipments":0, "units":0, "pastPromise":0, "pastExpected":0, "pastLimit":0}, inbound = (table = "SupplyShipment")
    set today = ##class(CrunchCo.Clock).Date(), limit = ##class(CrunchCo.Clock).Date(-##class(CrunchCo.Settings).Get("ToleranceDays"))
    set rows = ##class(CrunchCo.Screens.Tasks).Run("select s."_$select(inbound: "supplierId", 1: "customerId")_" as party, "_$select(inbound: "s.estimatedTimeOfArrival", 1: "s.committedTimeOfArrival")_" as expected, s.updatedEta as newDate, s.committedTimeOfArrival as promised, (select sum(l.quantityShipped) from SC_Data."_table_"Line l where l."_$select(inbound: "supplyShipmentId", 1: "salesShipmentId")_" = s.uid) as units from SC_Data."_table_" s where s.actualTimeOfArrival is null and s.cancelledDateTime is null")
    while rows.%Next() {
        set due = $extract($select(rows.%Get("newDate") '= "": rows.%Get("newDate"), 1: rows.%Get("expected")), 1, 10)
        set out.shipments = out.shipments + 1, out.units = out.units + rows.%Get("units")
        if today ] $extract(rows.%Get("promised"), 1, 10) set out.pastPromise = out.pastPromise + 1
        if today ] due set out.pastExpected = out.pastExpected + 1, late(rows.%Get("party")) = $get(late(rows.%Get("party"))) + 1
        if limit ] due set out.pastLimit = out.pastLimit + 1
        if '$isobject(days) || (due = "") || (limit ] due) continue
        set at = $zdateh(due, 3) - ##class(CrunchCo.Clock).Today()
        if at < 0 { set lateUnits(-at) = $get(lateUnits(-at)) + rows.%Get("units") }
        elseif at < days.%Size() { set day = days.%Get(at), day.transit = day.transit + rows.%Get("units") }
    }
    return out
}

/// A percentage KPI, for one value of a dimension or for all: {value, base, percent}. SCO builds the queries from the KPI's
/// definition. Its own call rounds the percentage up to a whole number; this gives one decimal.
ClassMethod Kpi(name As %String, dimension As %String = "", member As %String = "") As %DynamicObject [ Private ]
{
    set api = "SC.Core.API.KPI.KpiApiImpl", kpi = $classmethod(api, "GetKpiDefinitionByName", name)
    if '$isobject(kpi) $$$ThrowStatus($$$ERROR($$$GeneralError, "No KPI "_name))
    set names = ##class(%ListOfDataTypes).%New(), members = ##class(%ListOfDataTypes).%New()
    if dimension '= "" do names.Insert(dimension), members.Insert(member)
    set value = +$classmethod(api, "ExecuteMdxQuery", $classmethod(api, "ConstructKpiValueMdx", kpi, names.Count(), names, members)).%GetOrdinalValue(1, 1)
    set base = +$classmethod(api, "ExecuteMdxQuery", $classmethod(api, "constructKpiValueBaseMdx", kpi, names.Count(), names, members)).%GetOrdinalValue(1, 1)
    return {"value":(value), "base":(base), "percent":($select(base: +$fnumber(value / base * 100, "", 1), 1: ""))}
}

}
