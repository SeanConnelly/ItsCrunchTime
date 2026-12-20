/// One input of a Scenario Analysis run.
Class CrunchCo.Msg.ScenarioParameter Extends (%SerialObject, %JSON.Adaptor)
{

Property parameterName As %String(MAXLEN = 64);

Property value As %String(MAXLEN = 256);

}
