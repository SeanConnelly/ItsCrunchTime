/// Read a Scenario Analysis run.
Class CrunchCo.Msg.ScenarioQuery Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property RunId As %String(MAXLEN = 64);

}
