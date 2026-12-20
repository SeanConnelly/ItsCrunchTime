/// SCO's Scenario Analysis, through its REST API: start a run, read it, resolve it.
Class CrunchCo.Operation.ScenarioAnalysis Extends CrunchCo.Operation.Http
{

Method Start(request As CrunchCo.Msg.ScenarioStart, Output response As CrunchCo.Msg.ScenarioRun) As %Status
{
    set response = ##class(CrunchCo.Msg.ScenarioRun).%New()
    return ..Send("POST", "/scenarioanalysis", request, response)
}

Method Read(request As CrunchCo.Msg.ScenarioQuery, Output response As CrunchCo.Msg.ScenarioRun) As %Status
{
    set response = ##class(CrunchCo.Msg.ScenarioRun).%New()
    return ..Send("GET", "/scenarioanalysis/"_request.RunId, , response)
}

Method Resolve(request As CrunchCo.Msg.ScenarioChoice, Output response As Ens.Response) As %Status
{
    return ..Send("POST", "/resolvescenarioanalysis", request)
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="CrunchCo.Msg.ScenarioStart"><Method>Start</Method></MapItem>
  <MapItem MessageType="CrunchCo.Msg.ScenarioQuery"><Method>Read</Method></MapItem>
  <MapItem MessageType="CrunchCo.Msg.ScenarioChoice"><Method>Resolve</Method></MapItem>
</MapItems>
}

}
