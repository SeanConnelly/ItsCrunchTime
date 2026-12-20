/// Purchase order lines in SCO: the only item that writes them. The order keeps the dates it was placed with, and
/// <class>CrunchCo.FirstDate</class> the line's first dates.
Class CrunchCo.Operation.OrderRecords Extends Ens.BusinessOperation
{

Parameter INVOCATION = "Queue";

Method Change(request As CrunchCo.Msg.OrderLineChange, Output response As Ens.Response) As %Status
{
    set line = ##class(SC.Data.PurchaseOrderLine).uidIndexOpen(request.LineId, , .sc)
    if '$isobject(line) return $$$ERROR($$$GeneralError, "No purchase order line "_request.LineId_" in SCO")
    if request.Kind = "Cancel" set line.status = "CANCELLED" return line.%Save()
    set sc = ##class(CrunchCo.FirstDate).Keep(request.LineId)
    if $$$ISERR(sc) return sc
    set arrives = ##class(CrunchCo.Facts).ArrivesWhenShipped(request.LineId, request.ShipDate)
    set line.requestedShipDate = request.ShipDate_" 00:00:00", line.requestedDeliveryDate = arrives_" 00:00:00"
    return line.%Save()
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="CrunchCo.Msg.OrderLineChange"><Method>Change</Method></MapItem>
</MapItems>
}

}
