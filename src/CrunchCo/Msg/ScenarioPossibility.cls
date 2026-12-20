/// One possibility of a Scenario Analysis run.
Class CrunchCo.Msg.ScenarioPossibility Extends (%SerialObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property snapshotId As %String(MAXLEN = 64);

/// The rule and its parameter, as "CCBringForward ( lineId : 4df1...-20 )".
Property transformationRuleName As %String(MAXLEN = 512);

Property impactResultItems As list Of CrunchCo.Msg.ScenarioImpact;

/// The value of the rule's parameter.
Method Parameter() As %String
{
    return $zstrip($piece($piece($piece(..transformationRuleName, "(", 2), ")"), ":", 2), "<>W")
}

Method Impact(name As %String) As %Numeric
{
    set key = ""
    for { set impact = ..impactResultItems.GetNext(.key)  quit:key=""  if impact.impactName = name return +impact.impactResult }
    return 0
}

}
