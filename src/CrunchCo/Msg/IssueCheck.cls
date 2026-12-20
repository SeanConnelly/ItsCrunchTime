/// To SCO: analyse this issue again. A closed issue is reopened first.
Class CrunchCo.Msg.IssueCheck Extends (Ens.Request, %JSON.Adaptor)
{

Property IssueUid As %String(MAXLEN = 64);

Property ProcessName As %String(MAXLEN = 64);

}
