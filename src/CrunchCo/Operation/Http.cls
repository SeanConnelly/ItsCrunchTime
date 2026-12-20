/// Base of the operations that talk to another system with JSON over HTTP. The address, the credentials and the
/// timeouts are adapter settings on each item.
/// <p>A system that does not answer, or answers 5xx, is tried again every Retry Interval until Failure Timeout, and
/// then reported as an error to the caller. An instruction (POST) a person has decided on is tried for longer, when
/// Instruction Timeout is set, so that nobody has to decide again because a system was down. 404 is an answer: the system does not know the record.</p>
Class CrunchCo.Operation.Http Extends Ens.BusinessOperation [ Abstract ]
{

Parameter ADAPTER = "EnsLib.HTTP.OutboundAdapter";

Property Adapter As EnsLib.HTTP.OutboundAdapter;

Parameter INVOCATION = "Queue";

/// Seconds an instruction is tried for. Empty: Failure Timeout, as for a question.
Property InstructionTimeout As %Integer(MINVAL = 0);

/// Failure Timeout as it is set on the item.
Property QuestionTimeout As %Numeric [ Private ];

Parameter SETTINGS = "InstructionTimeout:Basic";

Method OnInit() As %Status
{
    set ..QuestionTimeout = ..FailureTimeout
    return ##super()
}

/// Send <var>body</var> (an object with a JSON form, or none) to <var>path</var> under the item's URL.
/// <var>answer</var>: an object to fill from the reply, or none. <var>found</var> is 0 for a 404.
Method Send(verb As %String, path As %String, body As %JSON.Adaptor = "", answer As %JSON.Adaptor = "", Output found As %Boolean) As %Status
{
    set ..FailureTimeout = $select((verb = "GET") || (..InstructionTimeout = ""): ..QuestionTimeout, 1: ..InstructionTimeout)
    set http = ##class(%Net.HttpRequest).%New(), http.ContentType = "application/json", found = 1
    if $isobject(body) {
        set sc = body.%JSONExportToStream(.json)
        if $$$ISERR(sc) return sc
        do http.EntityBody.CopyFrom(json)
    }
    set sc = ..Adapter.SendFormDataArray(.reply, verb, http, , , ..Adapter.URL_path)
    set code = $select($isobject($get(reply)): reply.StatusCode, 1: "")
    if code = 404 set found = 0 return $$$OK
    if $$$ISERR(sc) {
        set ..Retry = (code = "") || (code >= 500)
        return sc
    }
    if '$isobject(answer) || '$isobject(reply.Data) || (reply.Data.Size = 0) return $$$OK
    return answer.%JSONImport(reply.Data)
}

}
