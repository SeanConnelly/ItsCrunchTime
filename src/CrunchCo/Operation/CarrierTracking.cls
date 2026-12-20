/// A carrier: where a shipment is, and requests to trace it or to pay a claim. One item for each carrier; which item asks
/// which carrier is in the lookup table CarrierItem.
Class CrunchCo.Operation.CarrierTracking Extends CrunchCo.Operation.Http
{

Method Ask(request As CrunchCo.Msg.ShipmentQuery, Output response As CrunchCo.Msg.CarrierAnswer) As %Status
{
    set response = ##class(CrunchCo.Msg.CarrierAnswer).%New()
    return ..Send("GET", "/shipments/"_$zconvert(request.Reference, "O", "URL"), , response)
}

Method Instruct(request As CrunchCo.Msg.Instruction, Output response As CrunchCo.Msg.Receipt) As %Status
{
    set response = ##class(CrunchCo.Msg.Receipt).%New()
    return ..Send("POST", "/requests", request, response)
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="CrunchCo.Msg.ShipmentQuery"><Method>Ask</Method></MapItem>
  <MapItem MessageType="CrunchCo.Msg.Instruction"><Method>Instruct</Method></MapItem>
</MapItems>
}

}
