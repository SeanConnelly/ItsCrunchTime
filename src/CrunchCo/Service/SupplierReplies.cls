/// Replies from suppliers, one file each. The reference in the file says which question it answers.
Class CrunchCo.Service.SupplierReplies Extends Ens.BusinessService
{

Parameter ADAPTER = "EnsLib.File.InboundAdapter";

Method OnProcessInput(pInput As %Stream.Object, Output pOutput As %RegisteredObject) As %Status
{
    set reply = ##class(CrunchCo.Msg.SupplierReply).%New()
    set sc = reply.%JSONImport(pInput)
    if $$$ISERR(sc) return sc
    set reply.RepliedAt = ##class(CrunchCo.Clock).Now()
    return ..SendDeferredResponse(reply.Reference, reply)
}

}
