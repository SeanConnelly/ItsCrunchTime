/// Start a Scenario Analysis run in SCO.
Class CrunchCo.Msg.ScenarioStart Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property templateName As %String(%JSONFIELDNAME = "templateName", MAXLEN = 64);

Property contexts As list Of CrunchCo.Msg.ScenarioParameter(%JSONFIELDNAME = "contexts");

}
