Include %occStatus

/// What each record counts as today. The cubes in <class>CrunchCo.Cube</class> put every record in a level with
/// one of these, and the KPIs count the levels. Dates are counted from <class>CrunchCo.Clock</class>; the number
/// of days and the limits are settings (<class>CrunchCo.Settings</class>).
Class CrunchCo.Levels
{

/// A date that has to be met: OnTime, Late (past it), Overdue (past it by more than the tolerance) or NoDate.
ClassMethod Due(when As %String) As %String
{
    set days = ##class(CrunchCo.Clock).DaysTo(when)
    if days = "" return "NoDate"
    return $select(-days > ##class(CrunchCo.Settings).Get("ToleranceDays"): "Overdue", days < 0: "Late", 1: "OnTime")
}

/// A shipment, store or supplier: Arrived, GivenUp (lost, and sent or ordered again), or how it stands against the date it is expected. The carrier's own
/// estimate, when there is one, replaces the planned date.
ClassMethod Shipment(arrived As %String, givenUp As %String, carrierEstimate As %String, planned As %String) As %String
{
    if arrived '= "" return "Arrived"
    if givenUp '= "" return "GivenUp"
    return ..Due($select(carrierEstimate '= "": carrierEstimate, 1: planned))
}

/// A lot: None (no units), Hold, Expired, ShortDated, LeavesThisWeek (becomes short-dated in the save window), Good.
ClassMethod Lot(units As %Numeric, expires As %String, status As %String) As %String
{
    if units <= 0 return "None"
    if $zconvert(status, "U") = "HOLD" return "Hold"
    set days = ##class(CrunchCo.Clock).DaysTo(expires)
    if days = "" return "NoDate"
    if days < 0 return "Expired"
    set canShip = days - ##class(CrunchCo.Settings).Get("ShelfDays")
    if canShip <= 0 return "ShortDated"
    return $select(canShip <= ##class(CrunchCo.Settings).Get("SaveWindowDays"): "LeavesThisWeek", 1: "Good")
}

/// A store order line: Shipped, or how it stands against the order's committed ship date.
ClassMethod StoreLine(lineId As %String, orderId As %String, ordered As %Numeric) As %String
{
    if ..UnitsToShip(lineId, ordered) <= 0 return "Shipped"
    &sql(select committedShipDate, orderStatus into :due, :status from SC_Data.SalesOrder where uid = :orderId)
    if SQLCODE return "NoOrder"
    if '$listfind($listbuild("OPEN", "PARTIALSHIP"), $zconvert(status, "U")) return "Closed"
    return ..Due(due)
}

ClassMethod UnitsToShip(lineId As %String, ordered As %Numeric) As %Numeric
{
    set shipped = 0
    &sql(select sum(quantityShipped) into :shipped from SC_Data.SalesShipmentLine where salesOrderLineId = :lineId)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return ordered - shipped
}

/// 1 on one line of each order that has a line past its committed ship date, so that a sum counts orders.
ClassMethod CountsLateOrder(lineId As %String, orderId As %String, ordered As %Numeric) As %Boolean
{
    if '$listfind($listbuild("Late", "Overdue"), ..StoreLine(lineId, orderId, ordered)) return 0
    set lines = ##class(%SQL.Statement).%ExecDirect(, "select uid, quantity from SC_Data.SalesOrderLine where salesOrderId = ? order by uid", orderId)
    while lines.%Next() {
        if ..UnitsToShip(lines.%Get("uid"), lines.%Get("quantity")) > 0 return (lines.%Get("uid") = lineId)
    }
    return 0
}

/// How a line of a closed order was shipped: FirstTime, or SecondShipment when its first shipment left without it
/// (a shipment line with no units). Open: the order is not closed.
ClassMethod FirstTime(lineId As %String, orderId As %String) As %String
{
    set status = ""
    &sql(select orderStatus into :status from SC_Data.SalesOrder where uid = :orderId)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    if $zconvert(status, "U") '= "CLOSED" return "Open"
    &sql(select count(*) into :missed from SC_Data.SalesShipmentLine where salesOrderLineId = :lineId and quantityShipped = 0)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return $select(missed: "SecondShipment", 1: "FirstTime")
}

/// Value of the units shipped of a store order line: the line's value in proportion to the units shipped, because
/// the shipment lines carry no value.
ClassMethod ValueShipped(lineId As %String, ordered As %Numeric, value As %Numeric) As %Numeric
{
    return $select(ordered: value * (ordered - ..UnitsToShip(lineId, ordered)) / ordered, 1: 0)
}

/// The store of a store order line.
ClassMethod Store(orderId As %String) As %String
{
    set store = ""
    &sql(select customerId into :store from SC_Data.SalesOrder where uid = :orderId)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return store
}

/// A purchase order line: Cancelled, Shipped, or how it stands against the date the supplier is to ship it.
ClassMethod PurchaseLine(lineId As %String, orderId As %String, ordered As %Numeric, shipBy As %String, status As %String) As %String
{
    if $zconvert(status, "U") = "CANCELLED" return "Cancelled"
    set shipped = 0
    &sql(select sum(quantityShipped) into :shipped from SC_Data.SupplyShipmentLine where purchaseOrderLineId = :lineId)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    if ordered <= shipped return "Shipped"
    if shipBy = "" {
        &sql(select requestedShipDate into :shipBy from SC_Data.PurchaseOrder where uid = :orderId)
        if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    }
    return ..Due(shipBy)
}

/// The supplier of a purchase order.
ClassMethod Supplier(orderId As %String) As %String
{
    set supplier = ""
    &sql(select supplierId into :supplier from SC_Data.PurchaseOrder where uid = :orderId)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return supplier
}

/// A humid spell, held as an SCO exception: Open, Ended, or Other for an exception of another type.
ClassMethod Spell(type As %String, action As %String) As %String
{
    if type '= "Humidity" return "Other"
    return $select(action = "Ended": "Ended", 1: "Open")
}

}
