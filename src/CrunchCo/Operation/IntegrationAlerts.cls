/// Keeps an SCO exception of type Integration for an outside system that failed, one for each system and day. No issue is raised:
/// the Issues screen shows one line.
Class CrunchCo.Operation.IntegrationAlerts Extends Ens.BusinessOperation
{

Parameter INVOCATION = "Queue";

Method Record(request As Ens.AlertRequest, Output response As Ens.Response) As %Status
{
    set uid = "INT-"_$translate(request.SourceConfigName, " ")_"-"_##class(CrunchCo.Clock).Date()
    set exception = ##class(SC.Data.SCException).uidIndexOpen(uid)
    if '$isobject(exception) set exception = ##class(SC.Data.SCException).%New(), exception.uid = uid
    set exception.type = "Integration", exception.category = "Outside system", exception.source = request.SourceConfigName
    set exception.reason = $extract(request.AlertText, 1, 1000), exception.description = request.SourceConfigName_" did not answer"
    return exception.%Save()
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="Ens.AlertRequest"><Method>Record</Method></MapItem>
</MapItems>
}

}
