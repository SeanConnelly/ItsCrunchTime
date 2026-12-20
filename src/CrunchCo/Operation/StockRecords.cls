/// Lots in SCO: the only item that writes them.
Class CrunchCo.Operation.StockRecords Extends Ens.BusinessOperation
{

Parameter INVOCATION = "Queue";

Method ChangeLot(request As CrunchCo.Msg.StockChange, Output response As Ens.Response) As %Status
{
    set lot = ##class(SC.Data.ProductInventory).uidIndexOpen(request.LotId, , .sc)
    if '$isobject(lot) return $$$ERROR($$$GeneralError, "No lot "_request.LotId_" in SCO")
    if request.Units '= "" set lot.quantity = request.Units
    if request.Status '= "" set lot.status = request.Status
    return lot.%Save()
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="CrunchCo.Msg.StockChange"><Method>ChangeLot</Method></MapItem>
</MapItems>
}

}
