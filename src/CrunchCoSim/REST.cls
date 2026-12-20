/// The outside systems of the test environment, behind one web application. The weather service is not here: it is a
/// container of its own (src/weather/server.py). What the carriers answer is in our own dataset
/// (src/dataset); the warehouse system answers by fixed rules. So every installation answers the same. It stands in for the interfaces only: its answers say nothing about a real warehouse.
/// <p>POST /{system}/outage {"seconds":n} makes a system refuse requests. GET /log lists what the systems were told.
/// POST /reset clears both.</p>
Class CrunchCoSim.REST Extends %CSP.REST
{

Parameter CONTENTTYPE = "application/json";

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
<Route Url="/log" Method="GET" Call="ListLog"/>
<Route Url="/reset" Method="POST" Call="Reset"/>
<Route Url="/:system/outage" Method="POST" Call="Outage"/>
<Route Url="/bayline/lots/:lot" Method="GET" Call="Lot"/>
<Route Url="/bayline/stock/:component" Method="GET" Call="Stock"/>
<Route Url="/bayline/picks/:line" Method="GET" Call="Pick"/>
<Route Url="/:carrier/shipments/:shipment" Method="GET" Call="Shipment"/>
<Route Url="/:system/:what" Method="POST" Call="Told"/>
</Routes>
}

/// A system that is down answers 503 to everything but the switch itself.
ClassMethod OnPreDispatch(url As %String, method As %String, ByRef continue As %Boolean) As %Status
{
    set continue = 1, system = $piece(url, "/", 2)
    if (url [ "/outage") || ($get(^CrunchCoSim.Outage(system)) <= $zhorolog) return $$$OK
    set continue = 0, %response.Status = "503 Service Unavailable"
    return $$$OK
}

ClassMethod Outage(system As %String) As %Status
{
    set ^CrunchCoSim.Outage(system) = $zhorolog + ##class(%DynamicObject).%FromJSON(%request.Content).seconds
    return ..Answer({"system":(system), "down":true})
}

/// Expired lots are blocked, lots it was told to scrap are scrapped, every other lot is available.
ClassMethod Lot(lot As %String) As %Status
{
    &sql(select quantity, expirationDate into :units, :expires from SC_Data.ProductInventory where uid = :lot)
    if SQLCODE return ..NotFound()
    &sql(select count(*) into :scrapped from CrunchCoSim.Log where Target = 'bayline' and What = 'Scrap' and Reference = :lot)
    set state = $select(scrapped: "Scrapped", ##class(CrunchCo.Clock).DaysTo(expires) < 0: "Blocked", 1: "Available")
    return ..Answer({"lot":(lot), "state":(state), "units":(units)})
}

/// Units of a component that can ship, counted as SCO's extract has them.
ClassMethod Stock(component As %String) As %Status
{
    return ..Answer({"component":(component), "units":(##class(CrunchCo.Projection).Run(component, 1).canShip)})
}

/// Store order lines: the order lines of the ten oldest late orders are released and waiting, the rest are not released.
ClassMethod Pick(line As %String) As %Status
{
    &sql(select o.committedShipDate into :due from SC_Data.SalesOrderLine l join SC_Data.SalesOrder o on o.uid = l.salesOrderId where l.uid = :line)
    if SQLCODE return ..NotFound()
    &sql(select count(*) into :told from CrunchCoSim.Log where Target = 'bayline' and What in ('Release', 'MoveUp') and Reference = :line)
    return ..Answer({"orderLine":(line), "state":($select(told || ($extract(due, 1, 10) '] "2026-12-05"): "Released", 1: "NotReleased"))})
}

/// Where a shipment is, from <class>CrunchCoSim.CarrierTracking</class>. Until the day it arrives has passed, the carrier gives that
/// day as its estimate.
ClassMethod Shipment(carrier As %String, shipment As %String) As %Status
{
    set row = ##class(CrunchCoSim.CarrierTracking).ByShipmentOpen(shipment)
    if '$isobject(row) || ($zconvert(row.Carrier, "L") '= carrier) return ..NotFound()
    if row.Outcome = "Lost" return ..Answer({"status":"Problem", "lastScanAt":(row.LastScanAt), "lastScanPlace":(row.LastScanPlace)})
    set today = ##class(CrunchCo.Clock).Today()
    if $zdate(today, 3) ] $extract(row.DeliveredAt, 1, 10) return ..Answer({"status":"Delivered", "deliveredAt":(row.DeliveredAt), "signedBy":(row.SignedBy), "lastScanAt":(row.DeliveredAt), "lastScanPlace":"Delivered"})
    return ..Answer({"status":"InTransit", "estimate":($extract(row.DeliveredAt, 1, 10)_" 12:00:00"), "lastScanAt":($zdate(today - 1, 3)_" 21:40:00"), "lastScanPlace":(row.LastScanPlace)})
}

/// Anything a system is told is logged and given a reference.
ClassMethod Told(system As %String, what As %String) As %Status
{
    set body = ##class(%DynamicObject).%FromJSON(%request.Content)
    set entry = ##class(CrunchCoSim.Log).%New(), entry.Target = system, entry.Body = body.%ToJSON()
    set entry.What = $select(body.kind '= "": body.kind, 1: what)
    set entry.Reference = $select(body.reference '= "": body.reference, body.lot '= "": body.lot, 1: body.orderLine)
    set sc = entry.%Save()
    if $$$ISERR(sc) return sc
    return ..Answer({"reference":($zconvert($extract(system), "U")_"-"_(100000 + entry.%Id()))})
}

ClassMethod ListLog() As %Status
{
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select LoggedAt, Target, What, Reference, Body from CrunchCoSim.Log order by ID"), list = []
    if rows.%SQLCODE < 0 return $$$ERROR($$$SQLCode, rows.%SQLCODE, rows.%Message)
    while rows.%Next() { do list.%Push({"at":(rows.LoggedAt), "system":(rows.Target), "what":(rows.What), "reference":(rows.Reference), "body":(##class(%DynamicObject).%FromJSON(rows.Body))}) }
    return ..Answer(list)
}

ClassMethod Reset() As %Status
{
    kill ^CrunchCoSim.Outage
    &sql(delete from CrunchCoSim.Log)
    return ..Answer({"reset":true})
}

ClassMethod Answer(body As %DynamicAbstractObject) As %Status [ Private ]
{
    write body.%ToJSON()
    return $$$OK
}

ClassMethod NotFound() As %Status [ Private ]
{
    set %response.Status = ..#HTTP404NOTFOUND
    return $$$OK
}

}
