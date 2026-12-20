Include %occStatus

/// The steps of the Scenario Analysis template CCShortage (shortage-template.json): which open order lines of a short
/// component can be brought forward to the day it is needed, and what each would leave short.
/// <p>The projection (<class>CrunchCo.Projection</class>) is run on the copy of the data, so the issue, the chart and the
/// possibilities give the same figures.</p>
Class CrunchCo.Scenario.Shortage Extends Ens.Rule.FunctionSet
{

/// The possibilities: open lines of the component that arrive after the day it is needed and can still ship in time.
ClassMethod Lines(productId As %String, needBy As %String, samRunContext As %DynamicObject) As %ListOfDataTypes
{
    set list = ##class(%ListOfDataTypes).%New(), today = ##class(CrunchCo.Clock).Date()
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select l.uid from SC_Data.PurchaseOrderLine l join SC_Data.PurchaseOrder o on o.uid = l.purchaseOrderId where l.productId = ? and o.orderStatus in (?, ?) and (l.status is null or l.status <> ?) and isnull(l.requestedDeliveryDate, o.requestedDeliveryDate) > ?", productId, "OPEN", "PARTIALSHIP", "CANCELLED", needBy_" 23:59:59")
    while rows.%Next() {
        set line = ##class(CrunchCo.Facts).OrderLine(rows.%Get("uid"))
        if (line.units > 0) && ..NotBefore(line.shipBy, today) && ..NotBefore(..ShipBy(line.lineId, needBy), today) do list.Insert(line.lineId)
    }
    return list
}

/// Is a date (YYYY-MM-DD) on or after another?
ClassMethod NotBefore(date As %String, other As %String) As %Boolean [ Private ]
{
    return $zdateh(date, 3) >= $zdateh(other, 3)
}

/// The day a line has to ship to arrive on a day: the order's own days between shipping and arriving.
ClassMethod ShipBy(lineId As %String, arriveBy As %String) As %String
{
    set arrives = $zdateh(arriveBy, 3)
    return $zdate(arrives - ($zdateh(##class(CrunchCo.Facts).ArrivesWhenShipped(lineId, arriveBy), 3) - arrives), 3)
}

/// Bring one line forward on the copy of the data.
ClassMethod BringForward(lineId As %String, needBy As %String, samRunContext As %DynamicObject, snapshot As SC.Core.Analytics.SAM.Data.Internal.Snapshot) As %Status
{
    set changed = ##class(CrunchCo.Projection).Query(snapshot, "update SC_Data.PurchaseOrderLine set requestedDeliveryDate = ?, requestedShipDate = ? where uid = ?", needBy_" 00:00:00", ..ShipBy(lineId, needBy)_" 00:00:00", lineId)
    do snapshot.AddContext("", "", "lineId", lineId)
    return $$$OK
}

/// The line still has units to ship.
ClassMethod IsOpen(lineId As %String, samRunContext As %DynamicObject, snapshot As SC.Core.Analytics.SAM.Data.Internal.Snapshot) As %Boolean
{
    return ##class(CrunchCo.Facts).OrderLine(lineId).units > 0
}

/// Baskets short at the worst point of the shortage window.
ClassMethod BasketsShort(productId As %String, samRunContext As %DynamicObject, snapshot As SC.Core.Analytics.SAM.Data.Internal.Snapshot) As %String
{
    return ..Run(productId, snapshot).basketsShort
}

/// Units left at the lowest point; below zero, the units short.
ClassMethod Reserve(productId As %String, samRunContext As %DynamicObject, snapshot As SC.Core.Analytics.SAM.Data.Internal.Snapshot) As %String
{
    return ..Run(productId, snapshot).lowest
}

/// Days sooner than ordered that the supplier has to ship.
ClassMethod DaysSooner(lineId As %String, needBy As %String, samRunContext As %DynamicObject, snapshot As SC.Core.Analytics.SAM.Data.Internal.Snapshot) As %String
{
    return $zdateh(##class(CrunchCo.Facts).OrderLine(lineId).shipBy, 3) - $zdateh(..ShipBy(lineId, needBy), 3)
}

ClassMethod Run(productId As %String, snapshot) As %DynamicObject [ Private ]
{
    return ##class(CrunchCo.Projection).Run(productId, ##class(CrunchCo.Settings).Get("ShortageWindowDays"), snapshot)
}

/// For the rule Recommend Order Line: fewer baskets short is better, then more units in reserve, then the supplier having
/// to ship fewer days sooner than ordered.
ClassMethod CCBetterLine(optionA As %DynamicObject, optionB As %DynamicObject) As %String
{
    if optionA.CCBasketsShort '= optionB.CCBasketsShort return $select(optionA.CCBasketsShort < optionB.CCBasketsShort: "A", 1: "B")
    if optionA.CCReserve '= optionB.CCReserve return $select(optionA.CCReserve > optionB.CCReserve: "A", 1: "B")
    if optionA.CCDaysSooner '= optionB.CCDaysSooner return $select(optionA.CCDaysSooner < optionB.CCDaysSooner: "A", 1: "B")
    return "equal"
}

}
