/// Resolve a Scenario Analysis run with one of its possibilities: SCO then starts the call action.
Class CrunchCo.Msg.ScenarioChoice Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

/// SCO's API takes this name with a small a in the middle; its documentation has a capital.
Property RunId As %String(%JSONFIELDNAME = "scenarioanalysisId", MAXLEN = 64);

Property SnapshotId As %String(%JSONFIELDNAME = "snapshotId", MAXLEN = 64);

}
