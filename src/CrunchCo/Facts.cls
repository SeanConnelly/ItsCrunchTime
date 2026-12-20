Include %occStatus

/// Single facts read from SCO's records, for the processes.
Class CrunchCo.Facts
{

ClassMethod Name(productId As %String) As %String
{
    set name = productId
    &sql(select name into :name from SC_Data.Product where uid = :productId)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return name
}

/// What one unit costs: the average over its purchase order lines.
ClassMethod UnitCost(productId As %String) As %Numeric
{
    set cost = 0
    &sql(select avg(value / quantity) into :cost from SC_Data.PurchaseOrderLine where productId = :productId and quantity > 0 and value is not null)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return +cost
}

/// What a store pays for one basket: the average over its store order lines.
ClassMethod BasketPrice(productId As %String) As %Numeric
{
    set price = 0
    &sql(select avg(value / quantity) into :price from SC_Data.SalesOrderLine where productId = :productId and quantity > 0 and value is not null)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return +price
}

/// A lot's units as a share of the largest expired lot on hand.
ClassMethod ShareOfExpired(units As %Integer) As %Numeric
{
    set largest = 0, today = ##class(CrunchCo.Clock).Date()
    &sql(select max(quantity) into :largest from SC_Data.ProductInventory where quantity > 0 and expirationDate < :today)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return $select(largest > 0: $fnumber(units / largest, "", 2), 1: 1)
}

/// A whole number with thousands separators, as shown to a person.
ClassMethod Number(value As %Numeric) As %String
{
    return $fnumber(value, ",", 0)
}

/// "Mon 30 Nov" from a date or timestamp.
ClassMethod Day(when As %String) As %String
{
    if when = "" return ""
    set day = $zdateh($piece($translate(when, "T", " "), " "), 3)
    return $zdate(day, 11)_" "_(+$piece($zdate(day, 3), "-", 3))_" "_$piece($zdate(day, 6), " ", 1)
}

/// One column of one SCO record, "" when there is none.
ClassMethod Value(table As %String, uid As %String, column As %String) As %String
{
    set row = ##class(%SQL.Statement).%ExecDirect(, "select "_column_" as v from SC_Data."_table_" where uid = ?", uid)
    if row.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$SQLCode, row.%SQLCODE, row.%Message))
    return $select(row.%Next(): row.%Get("v"), 1: "")
}

/// Units on a shipment. <var>type</var>: SalesShipment (baskets) or SupplyShipment (components).
ClassMethod UnitsOn(type As %String, shipmentId As %String, productId As %String = "") As %Integer
{
    set sql = "select sum(quantityShipped) as v from SC_Data."_type_"Line where "_$select(type = "SalesShipment": "salesShipmentId", 1: "supplyShipmentId")_" = ?"
    set row = $select(productId = "": ##class(%SQL.Statement).%ExecDirect(, sql, shipmentId), 1: ##class(%SQL.Statement).%ExecDirect(, sql_" and productId = ?", shipmentId, productId))
    do row.%Next()
    return +row.%Get("v")
}

/// The components on a supplier shipment.
ClassMethod ComponentsOn(shipmentId As %String) As %List
{
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select productId from SC_Data.SupplyShipmentLine where supplyShipmentId = ? order by productId", shipmentId), list = ""
    while rows.%Next() { if '$listfind(list, rows.%Get("productId")) set list = list_$listbuild(rows.%Get("productId")) }
    return list
}

/// Names of a list of components, as "Candy Canes, Peppermint Bark".
ClassMethod Names(components As %List) As %String
{
    set names = ""
    for i = 1:1:$listlength(components) { set names = names_$listbuild(..Name($list(components, i))) }
    return $listtostring(names, ", ")
}

/// Does a new arrival date for a supplier shipment make any of its components shorter?
ClassMethod BreaksCover(shipmentId As %String, arrives As %String) As %Boolean
{
    set components = ..ComponentsOn(shipmentId), worse = 0
    for i = 1:1:$listlength(components) { set worse = ##class(CrunchCo.Projection).MakesShorter($list(components, i), {"shipment":(shipmentId), "date":(arrives)})  quit:worse }
    return worse
}

/// Can every component of the baskets on a store shipment be taken from stock that can ship?
ClassMethod CanReplace(shipmentId As %String) As %Boolean
{
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select %EXACT(b.itemId) as component, sum(b.quantity * l.quantityShipped) as units from SC_Data.SalesShipmentLine l join SC_Data.BOM b on b.productId = l.productId where l.salesShipmentId = ? group by b.itemId", shipmentId), can = 1
    while rows.%Next() && can { set can = ##class(CrunchCo.Projection).Run(rows.%Get("component"), 1).canShip >= rows.%Get("units") }
    return can
}

/// The text a lookup table holds for a key, or a default.
ClassMethod Lookup(table As %String, key As %String, default As %String = "") As %String
{
    return ##class(Ens.Util.FunctionSet).Lookup(table, key, default)
}

/// The share (0 to 1) a quantity has of a large one, for the rule Severity.
ClassMethod Share(units As %Numeric, large As %Numeric) As %Numeric
{
    return $select(large > units: $fnumber(units / large, "", 2), 1: 1)
}

/// What the processes need to know of a purchase order line: {lineId, component, name, supplierId, supplier, units (not
/// yet shipped), shipBy, deliverBy}. The line's own dates come before the order's.
ClassMethod OrderLine(lineId As %String) As %DynamicObject
{
    set row = ##class(%SQL.Statement).%ExecDirect(, "select l.productId, o.supplierId, l.quantity - isnull((select sum(s.quantityShipped) from SC_Data.SupplyShipmentLine s where s.purchaseOrderLineId = l.uid), 0) as units, isnull(l.requestedShipDate, o.requestedShipDate) as shipBy, isnull(l.requestedDeliveryDate, o.requestedDeliveryDate) as deliverBy from SC_Data.PurchaseOrderLine l join SC_Data.PurchaseOrder o on o.uid = l.purchaseOrderId where l.uid = ?", lineId)
    if row.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$SQLCode, row.%SQLCODE, row.%Message))
    if 'row.%Next() $$$ThrowStatus($$$ERROR($$$GeneralError, "No purchase order line "_lineId))
    return {"lineId":(lineId), "component":(row.%Get("productId")), "name":(..Name(row.%Get("productId"))), "supplierId":(row.%Get("supplierId")),
        "supplier":(..Value("Supplier", row.%Get("supplierId"), "name")), "units":(+row.%Get("units")),
        "shipBy":($piece(row.%Get("shipBy"), " ")), "deliverBy":($piece(row.%Get("deliverBy"), " "))}
}

/// The day a line arrives when it ships on <var>shipDate</var>: the days between the two dates of its order later.
ClassMethod ArrivesWhenShipped(lineId As %String, shipDate As %String) As %String
{
    &sql(select datediff('day', o.requestedShipDate, o.requestedDeliveryDate) into :days from SC_Data.PurchaseOrderLine l join SC_Data.PurchaseOrder o on o.uid = l.purchaseOrderId where l.uid = :lineId)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return $zdate($zdateh(shipDate, 3) + $select(+$get(days) > 0: days, 1: 0), 3)
}

/// The last question put to the supplier about a line and its ship date, or "" when there is none: {askedAt, until,
/// repliedAt, shipDate, closedShort, waiting}. A question about an earlier ship date does not count.
ClassMethod Asked(lineId As %String, shipBy As %String) As %DynamicObject
{
    &sql(select top 1 q.AskedAt, q.ReplyBy, r.RepliedAt, r.ShipDate, r.ClosedShort into :askedAt, :replyBy, :repliedAt, :shipDate, :closedShort
         from CrunchCo_Msg.SupplierRequest q left join CrunchCo_Msg.SupplierReply r on r.Reference = q.Reference
         where q.LineId = :lineId and q.Ask = 'ShipDate' and q.ShipBy = :shipBy and q.Reference is not null order by q.ID desc)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    if SQLCODE return ""
    return {"askedAt":(askedAt), "until":($extract(replyBy, 1, 10)), "repliedAt":(repliedAt), "shipDate":(shipDate), "closedShort":(+closedShort), "waiting":((repliedAt = "") && (replyBy ] ##class(CrunchCo.Clock).Now()))}
}

/// How a supplier is contacted: {method (request or telephone), hours, phone}, from the lookup table SupplierContact.
ClassMethod Contact(supplierId As %String) As %DynamicObject
{
    return {"method":(..Lookup("SupplierContact", supplierId_":method", "request")), "hours":(+..Lookup("SupplierContact", supplierId_":hours", 24)), "phone":(..Lookup("SupplierContact", supplierId_":phone"))}
}

/// A store order line: {store, basket, units (baskets to ship), due}.
ClassMethod StoreLine(lineId As %String) As %DynamicObject
{
    &sql(select l.productId, l.quantity, o.customerId, o.committedShipDate into :basket, :ordered, :store, :due from SC_Data.SalesOrderLine l join SC_Data.SalesOrder o on o.uid = l.salesOrderId where l.uid = :lineId)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return {"store":(..Value("Customer", store, "name")), "basketId":(basket), "basket":(..Name(basket)), "units":(##class(CrunchCo.Levels).UnitsToShip(lineId, ordered)), "due":($piece(due, " "))}
}

/// A component that this late line and another late line both need and that stock cannot give to both, or "".
ClassMethod FoughtOver(basketId As %String) As %String
{
    set parts = ##class(%SQL.Statement).%ExecDirect(, "select itemId from SC_Data.BOM where productId = ?", basketId), tolerance = ##class(CrunchCo.Settings).Get("ToleranceDays")
    while parts.%Next() {
        set component = parts.%Get("itemId")
        set need = ##class(%SQL.Statement).%ExecDirect(, "select count(*) as orderLines, sum((l.quantity - isnull((select sum(s.quantityShipped) from SC_Data.SalesShipmentLine s where s.salesOrderLineId = l.uid), 0)) * b.quantity) as units from SC_Data.SalesOrderLine l join SC_Data.SalesOrder o on o.uid = l.salesOrderId join SC_Data.BOM b on b.productId = l.productId and b.itemId = ? where o.orderStatus in (?, ?) and o.committedShipDate < ? and l.quantity > isnull((select sum(s.quantityShipped) from SC_Data.SalesShipmentLine s where s.salesOrderLineId = l.uid), 0)", component, "OPEN", "PARTIALSHIP", ##class(CrunchCo.Clock).Date(-tolerance))
        if need.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$SQLCode, need.%SQLCODE, need.%Message))
        do need.%Next()
        if (need.%Get("orderLines") > 1) && (need.%Get("units") > ##class(CrunchCo.Projection).Run(component, 1).canShip) return component
    }
    return ""
}

/// The units of a lot that open orders and the plan will use before it becomes short-dated, after older lots.
ClassMethod UsedInTime(lotId As %String) As %DynamicObject
{
    &sql(select productId, quantity, expirationDate into :product, :units, :expires from SC_Data.ProductInventory where uid = :lotId)
    if SQLCODE $$$ThrowSQLCODE(SQLCODE, $get(%msg))
    set days = ##class(CrunchCo.Clock).DaysTo(expires) - ##class(CrunchCo.Settings).Get("ShelfDays")
    set older = 0, need = ##class(CrunchCo.Projection).Run(product, days).need
    set lots = ##class(%SQL.Statement).%ExecDirect(, "select quantity, expirationDate, status from SC_Data.ProductInventory where productId = ? and quantity > 0 and expirationDate < ?", product, expires)
    while lots.%Next() { if ##class(CrunchCo.Levels).Lot(lots.%Get("quantity"), lots.%Get("expirationDate"), lots.%Get("status")) = "LeavesThisWeek" set older = older + lots.%Get("quantity") }
    set used = need - older
    return {"lastDay":(##class(CrunchCo.Clock).Date(days - 1)), "days":(days), "used":($select(used < 0: 0, used > units: units, 1: $fnumber(used, "", 0)))}
}

/// Supplier shipments in transit that carry a component and are past their expected arrival.
ClassMethod LateFor(productId As %String) As %ListOfDataTypes
{
    set list = ##class(%ListOfDataTypes).%New(), today = ##class(CrunchCo.Clock).Date()
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select distinct %EXACT(s.uid) as uid from SC_Data.SupplyShipment s join SC_Data.SupplyShipmentLine l on l.supplyShipmentId = s.uid where l.productId = ? and s.actualTimeOfArrival is null and s.cancelledDateTime is null and isnull(s.updatedEta, s.estimatedTimeOfArrival) < ?", productId, today)
    while rows.%Next() { do list.Insert(rows.%Get("uid")) }
    return list
}

/// The process that analyses an issue.
ClassMethod ProcessOf(issueUid As %String) As %String
{
    &sql(select k.analysisService into :process from SC_Data.Issue i join SC_Core_Analytics_KPI.KpiDefinition k on %SQLUPPER(k.name) = %SQLUPPER(i.triggerObjectId) where i.uid = :issueUid)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return $get(process)
}

/// The short-dated lots of a component, and those already set aside: head office can change its decision.
ClassMethod ShortDatedLots(productId As %String) As %ListOfDataTypes
{
    set list = ##class(%ListOfDataTypes).%New()
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select uid, quantity, expirationDate, status from SC_Data.ProductInventory where productId = ? and quantity > 0 order by expirationDate", productId)
    while rows.%Next() {
        set level = ##class(CrunchCo.Levels).Lot(rows.%Get("quantity"), rows.%Get("expirationDate"), rows.%Get("status")), days = ##class(CrunchCo.Clock).DaysTo(rows.%Get("expirationDate"))
        if (level = "ShortDated") || ((level = "Hold") && (days '= "") && (days >= 0)) do list.Insert(rows.%Get("uid"))
    }
    return list
}

}
