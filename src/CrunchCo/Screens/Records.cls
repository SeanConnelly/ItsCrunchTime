Include %occStatus

/// The record behind an issue, in the terms the Issues screen shows it: one method for each KPI, with its name.
/// value: what it is worth. Goods at the average cost on purchase orders, baskets at the average price to stores.
Class CrunchCo.Screens.Records
{

ClassMethod CCStoreDeliveryOverdue(uid As %String) As %DynamicObject
{
    set out = ..One("select c.name as store, r.name as carrier, s.committedTimeOfArrival as due, s.actualShipDate as shipped, (select sum(l.quantityShipped) from SC_Data.SalesShipmentLine l where l.salesShipmentId = s.uid) as units from SC_Data.SalesShipment s join SC_Data.Customer c on c.uid = s.customerId join SC_Data.Carrier r on r.uid = s.carrierId where s.uid = ?", uid), out.value = 0
    set rows = ##class(CrunchCo.Screens.Tasks).Run("select productId, quantityShipped as units from SC_Data.SalesShipmentLine where salesShipmentId = ?", uid)
    while rows.%Next() { set out.value = out.value + (rows.%Get("units") * ##class(CrunchCo.Facts).BasketPrice(rows.%Get("productId"))) }
    return out
}

ClassMethod CCInboundLate(uid As %String) As %DynamicObject
{
    set out = ..One("select p.name as supplier, r.name as carrier, s.estimatedTimeOfArrival as due, (select sum(l.quantityShipped) from SC_Data.SupplyShipmentLine l where l.supplyShipmentId = s.uid) as units from SC_Data.SupplyShipment s join SC_Data.Supplier p on p.uid = s.supplierId join SC_Data.Carrier r on r.uid = s.carrierId where s.uid = ?", uid)
    set out.components = ##class(CrunchCo.Screens.Tasks).List("select l.productId as id, min(%EXACT(p.name)) as name, sum(l.quantityShipped) as units from SC_Data.SupplyShipmentLine l join SC_Data.Product p on p.uid = l.productId where l.supplyShipmentId = ? group by l.productId", uid), out.value = 0, components = out.components.%GetIterator()
    while components.%GetNext(, .component) { set out.value = out.value + (component.units * ##class(CrunchCo.Facts).UnitCost(component.id)) }
    return out
}

ClassMethod CCPurchaseLinesLate(uid As %String) As %DynamicObject
{
    set line = ##class(CrunchCo.Facts).OrderLine(uid), asked = ##class(CrunchCo.Facts).Asked(uid, line.shipBy), contact = ##class(CrunchCo.Facts).Contact(line.supplierId)
    set out = {"supplier":(line.supplier), "component":(line.component), "name":(line.name), "units":(line.units), "due":(line.shipBy), "deliverBy":(line.deliverBy), "method":(contact.method), "phone":(contact.phone), "asked":(asked), "value":(line.units * ##class(CrunchCo.Facts).UnitCost(line.component))}
    // the date the line was late against, when a new one has been recorded since
    &sql(select shipBy into :was from CrunchCo.FirstDate where lineId = :uid)
    if 'SQLCODE, was '= "" set out.was = $extract(was, 1, 10)
    &sql(select top 1 AskedAt into :askedAt from CrunchCo_Msg.SupplierRequest where LineId = :uid and Ask = 'ShipDate' and Reference is not null order by ID)
    if 'SQLCODE set out.askedAt = askedAt
    return out
}

ClassMethod CCExpired(uid As %String) As %DynamicObject
{
    set out = ..One("select i.productId as component, p.name as name, i.expirationDate as due, i.quantity as units, p.standardCost as cost, p.productCategory as category from SC_Data.ProductInventory i join SC_Data.Product p on p.uid = i.productId where i.uid = ?", uid)
    set out.value = out.units * ##class(CrunchCo.Facts).UnitCost(out.component)
    return out
}

ClassMethod CCShipThisWeek(uid As %String) As %DynamicObject
{
    set out = ..CCExpired(uid), out.lastDay = $zdate($zdateh(out.due, 3) - ##class(CrunchCo.Settings).Get("ShelfDays") - 1, 3)
    return out
}

ClassMethod CCLateToPack(uid As %String) As %DynamicObject
{
    set out = ##class(CrunchCo.Facts).StoreLine(uid), out.value = out.units * ##class(CrunchCo.Facts).BasketPrice(out.basketId)
    return out
}

ClassMethod CCComponentShort(uid As %String) As %DynamicObject
{
    set run = ##class(CrunchCo.Projection).Run(uid, ##class(CrunchCo.Settings).Get("ShortageWindowDays"))
    return {"component":(uid), "name":(##class(CrunchCo.Facts).Name(uid)), "basketsShort":(run.basketsShort), "salesShort":(##class(CrunchCo.Projection).SalesShort(run)), "basis":(run.basis), "due":($select(run.basis = "orders": run.firstShort, 1: run.lowestDate)), "canShip":(run.canShip),
        "inbound":(..Deliveries(uid))}
}

/// What a short component has coming, to the end of the shortage window: shipments in transit (late ones whatever their
/// date) and open order lines, each with the day the projection counts it.
ClassMethod Deliveries(uid As %String) As %DynamicArray
{
    set today = ##class(CrunchCo.Clock).Date(), end = ##class(CrunchCo.Clock).Date(##class(CrunchCo.Settings).Get("ShortageWindowDays") - 1)_" 23:59:59"
    set out = ##class(CrunchCo.Screens.Tasks).List("select s.uid as record, p.name as supplier, l.quantityShipped as units, s.estimatedTimeOfArrival as due, s.updatedEta as newDate, ? as kind from SC_Data.SupplyShipment s join SC_Data.SupplyShipmentLine l on l.supplyShipmentId = s.uid join SC_Data.Supplier p on p.uid = s.supplierId where l.productId = ? and s.actualTimeOfArrival is null and s.cancelledDateTime is null and (s.estimatedTimeOfArrival < ? or isnull(s.updatedEta, s.estimatedTimeOfArrival) <= ?) order by s.estimatedTimeOfArrival", "shipment", uid, today, end)
    set lines = ##class(CrunchCo.Screens.Tasks).Run("select l.uid from SC_Data.PurchaseOrderLine l join SC_Data.PurchaseOrder o on o.uid = l.purchaseOrderId where l.productId = ? and o.orderStatus in (?, ?) and (l.status is null or l.status <> ?) and isnull(l.requestedDeliveryDate, o.requestedDeliveryDate) <= ? order by isnull(l.requestedDeliveryDate, o.requestedDeliveryDate), l.uid", uid, "OPEN", "PARTIALSHIP", "CANCELLED", end)
    while lines.%Next() {
        set line = ##class(CrunchCo.Facts).OrderLine(lines.%Get("uid"))
        if line.units > 0 do out.%Push({"record":(line.lineId), "supplier":(line.supplier), "units":(line.units), "due":(line.deliverBy), "newDate":"", "kind":"order"})
    }
    return out
}

ClassMethod CCComponentOver(uid As %String) As %DynamicObject
{
    set run = ##class(CrunchCo.Projection).Run(uid, ##class(CrunchCo.Settings).Get("ChartDays"))
    set out = {"component":(uid), "name":(##class(CrunchCo.Facts).Name(uid)), "canShip":(run.canShip), "inTransit":(run.inTransit), "onOrder":(run.onOrder), "unitCost":(##class(CrunchCo.Facts).UnitCost(uid)), "cancel":(##class(CrunchCo.OrderAdvice).Units(uid, "CANCEL")), "leaving":(run.leaving), "upper":(+##class(CrunchCo.Screens.Cover).Upper(uid)), "lines":[]}
    set lines = ##class(CrunchCo.Screens.Tasks).Run("select l.uid from SC_Data.PurchaseOrderLine l join SC_Data.PurchaseOrder o on o.uid = l.purchaseOrderId where l.productId = ? and o.orderStatus in (?, ?) and (l.status is null or l.status <> ?) order by isnull(l.requestedShipDate, o.requestedShipDate), l.uid", uid, "OPEN", "PARTIALSHIP", "CANCELLED")
    while lines.%Next() {
        set line = ##class(CrunchCo.Facts).OrderLine(lines.%Get("uid"))
        set lineId = line.lineId
        &sql(select shipBy into :first from CrunchCo.FirstDate where lineId = :lineId)
        if line.units > 0 do out.lines.%Push({"supplier":(line.supplier), "units":(line.units), "shipBy":(line.shipBy), "deliverBy":(line.deliverBy), "firstShipBy":($select(SQLCODE: "", 1: $piece(first, " "))), "advice":(..Advice(lineId))})
    }
    return out
}

/// What IRIS worked out about an order line: {action, reason, value, askBy}, or "" before it has.
ClassMethod Advice(lineId As %String) As %DynamicObject
{
    set advice = ##class(CrunchCo.OrderAdvice).ByLineOpen(lineId)
    return $select($isobject(advice): {"action":(advice.Action), "reason":(advice.Reason), "value":(advice.Value), "askBy":(advice.AskBy)}, 1: "")
}

ClassMethod CCHumidity(uid As %String) As %DynamicObject
{
    set spell = ##class(SC.Data.SCException).uidIndexOpen(uid)
    if '$isobject(spell) return {}
    set out = ##class(%DynamicObject).%FromJSON(spell.actionDetails), out.due = out.from, out.readings = ..Humidity(spell.associatedObjectId)
    return out
}

/// The next seven days at a warehouse: [{date, forecast, measured, latest, at}].
ClassMethod Humidity(location As %String) As %DynamicArray
{
    set out = []
    for day = 0:1:6 {
        set when = ##class(CrunchCo.Clock).Today() + day, row = {"date":($zdate(when, 3)), "forecast":"", "measured":"", "latest":"", "at":""}
        set forecast = ##class(CrunchCo.HumidityReading).ByDayOpen(location, when, "Forecast"), measured = ##class(CrunchCo.HumidityReading).ByDayOpen(location, when, "Measured")
        if $isobject(forecast) set row.forecast = +forecast.percent
        if $isobject(measured) set row.measured = +measured.percent, row.latest = +measured.latest, row.at = $extract(measured.at, 12, 16)
        do out.%Push(row)
    }
    return out
}

ClassMethod One(sql As %String, uid As %String) As %DynamicObject [ Private ]
{
    set list = ##class(CrunchCo.Screens.Tasks).List(sql, uid)
    return $select(list.%Size(): list.%Get(0), 1: {})
}

}
