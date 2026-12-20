/// Ledgerline, the purchasing system.
Class CrunchCo.Operation.PurchasingSystem Extends CrunchCo.Operation.Http
{

Method PostWriteOff(request As CrunchCo.Msg.WriteOff, Output response As CrunchCo.Msg.Receipt) As %Status
{
    set response = ##class(CrunchCo.Msg.Receipt).%New()
    return ..Send("POST", "/writeoffs", request, response)
}

Method ChangeLine(request As CrunchCo.Msg.OrderLineChange, Output response As CrunchCo.Msg.Receipt) As %Status
{
    set response = ##class(CrunchCo.Msg.Receipt).%New()
    return ..Send("POST", "/orderlines", request, response)
}

Method Order(request As CrunchCo.Msg.Instruction, Output response As CrunchCo.Msg.Receipt) As %Status
{
    set response = ##class(CrunchCo.Msg.Receipt).%New()
    return ..Send("POST", "/orders", request, response)
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="CrunchCo.Msg.WriteOff"><Method>PostWriteOff</Method></MapItem>
  <MapItem MessageType="CrunchCo.Msg.OrderLineChange"><Method>ChangeLine</Method></MapItem>
  <MapItem MessageType="CrunchCo.Msg.Instruction"><Method>Order</Method></MapItem>
</MapItems>
}

}
