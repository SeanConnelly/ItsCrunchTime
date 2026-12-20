/// What came of asking SCO to analyse an issue again.
Class CrunchCo.Msg.IssueChecked Extends Ens.Response
{

/// An analysis of the issue is running, and SCO takes no second one: ask again later.
Property Busy As %Boolean [ InitialExpression = 0 ];

}
