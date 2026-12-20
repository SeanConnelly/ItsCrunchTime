/// Shipments in SCO, to stores and from suppliers: the only item that writes them.
Class CrunchCo.Operation.ShipmentRecords Extends Ens.BusinessOperation
{

Parameter INVOCATION = "Queue";

Method Update(request As CrunchCo.Msg.ShipmentUpdate, Output response As Ens.Response) As %Status
{
    // the tracking record first: SCO resets two fields of the shipment when one is created
    set track = ##class(SC.Data.ShipmentTracking).%New()
    set track.uid = "CC-"_request.%Id(), track.shipmentId = request.ShipmentId, track.shipmentType = request.Type
    set track.trackingServiceProvider = request.Carrier, track.datasource = "CrunchCo", track.trackingServiceShipmentMessage = request.Text
    if request.Estimate '= "" set track.etaDateTimeLocalTime = request.Estimate
    set sc = track.%Save()
    if $$$ISERR(sc) return sc
    set shipment = $classmethod("SC.Data."_request.Type, "uidIndexOpen", request.ShipmentId, , .sc)
    if '$isobject(shipment) return $$$ERROR($$$GeneralError, "No shipment "_request.ShipmentId_" in SCO")
    if request.Estimate '= "" set shipment.updatedEta = request.Estimate
    if request.ArrivedAt '= "" set shipment.actualTimeOfArrival = request.ArrivedAt, shipment.status = "DELIVERED"
    if request.GivenUp set shipment.cancelledDateTime = ##class(CrunchCo.Clock).Date()_" 00:00:00"
    return shipment.%Save()
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="CrunchCo.Msg.ShipmentUpdate"><Method>Update</Method></MapItem>
</MapItems>
}

}
