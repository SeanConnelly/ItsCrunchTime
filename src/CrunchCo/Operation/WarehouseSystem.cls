/// Bayline, the warehouse management system: what state stock is in, and what the warehouse is to do.
Class CrunchCo.Operation.WarehouseSystem Extends CrunchCo.Operation.Http
{

Method AskLot(request As CrunchCo.Msg.LotQuery, Output response As CrunchCo.Msg.LotState) As %Status
{
    set response = ##class(CrunchCo.Msg.LotState).%New()
    set sc = ..Send("GET", "/lots/"_$zconvert(request.LotId, "O", "URL"), , response, .found)
    set response.Found = found
    return sc
}

Method Instruct(request As CrunchCo.Msg.Instruction, Output response As CrunchCo.Msg.Receipt) As %Status
{
    set response = ##class(CrunchCo.Msg.Receipt).%New()
    return ..Send("POST", "/instructions", request, response)
}

Method AskPick(request As CrunchCo.Msg.PickQuery, Output response As CrunchCo.Msg.PickState) As %Status
{
    set response = ##class(CrunchCo.Msg.PickState).%New()
    return ..Send("GET", "/picks/"_$zconvert(request.LineId, "O", "URL"), , response)
}

Method AskStock(request As CrunchCo.Msg.StockQuery, Output response As CrunchCo.Msg.StockCount) As %Status
{
    set response = ##class(CrunchCo.Msg.StockCount).%New()
    return ..Send("GET", "/stock/"_$zconvert(request.ComponentId, "O", "URL"), , response)
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="CrunchCo.Msg.LotQuery"><Method>AskLot</Method></MapItem>
  <MapItem MessageType="CrunchCo.Msg.Instruction"><Method>Instruct</Method></MapItem>
  <MapItem MessageType="CrunchCo.Msg.PickQuery"><Method>AskPick</Method></MapItem>
  <MapItem MessageType="CrunchCo.Msg.StockQuery"><Method>AskStock</Method></MapItem>
</MapItems>
}

}
