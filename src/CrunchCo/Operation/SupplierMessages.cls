/// Questions to suppliers, one file for each. The reply comes back through Supplier Replies, hours or days later: the
/// response is deferred, and its token is the reference the supplier gives back.
Class CrunchCo.Operation.SupplierMessages Extends Ens.BusinessOperation
{

Parameter ADAPTER = "EnsLib.File.OutboundAdapter";

Property Adapter As EnsLib.File.OutboundAdapter;

Parameter INVOCATION = "Queue";

Method Ask(request As CrunchCo.Msg.SupplierRequest, Output response As CrunchCo.Msg.SupplierReply) As %Status
{
    set sc = ..DeferResponse(.token)
    if $$$ISERR(sc) return sc
    set request.Reference = token, sc = request.%Save()
    if $$$ISERR(sc) return sc
    set sc = request.%JSONExportToString(.json)
    if $$$ISERR(sc) return sc
    return ..Adapter.PutString(request.%Id()_".json", json)
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="CrunchCo.Msg.SupplierRequest"><Method>Ask</Method></MapItem>
</MapItems>
}

}
