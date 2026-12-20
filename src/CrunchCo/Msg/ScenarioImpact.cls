/// One impact of a possibility.
Class CrunchCo.Msg.ScenarioImpact Extends (%SerialObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property impactName As %String(MAXLEN = 64);

Property impactResult As %String(MAXLEN = 256);

}
