/// Stands in for the suppliers: reads each question and, for the suppliers that reply, writes the reply.
/// <p>Who replies, and with which day, is in <class>CrunchCoSim.SupplierReply</class>.</p>
Class CrunchCoSim.Suppliers Extends Ens.BusinessService
{

Parameter ADAPTER = "EnsLib.File.InboundAdapter";

/// The folder the replies are written to.
Property ReplyPath As %String(MAXLEN = 512);

Parameter SETTINGS = "ReplyPath:Basic";

Method OnProcessInput(pInput As %Stream.Object, Output pOutput As %RegisteredObject) As %Status
{
    set question = ##class(%DynamicObject).%FromJSON(pInput)
    set answer = ##class(CrunchCoSim.SupplierReply).ByQuestionOpen(question.supplier, question.ask)
    if '$isobject(answer) || 'answer.Replies return $$$OK
    set reply = {"reference":(question.reference), "shipDate":($select(answer.ShipDate = "": question.shipBy, 1: $zdate(answer.ShipDate, 3)))}
    set file = ##class(%Stream.FileCharacter).%New()
    set sc = file.LinkToFile(..ReplyPath_question.orderLine_"-"_$translate($zhorolog, ".")_".json")
    if $$$ISERR(sc) return sc
    do file.Write(reply.%ToJSON())
    return file.%Save()
}

}
