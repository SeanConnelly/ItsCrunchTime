/// The part of an SCO issue that is changed to reopen or close it.
Class CrunchCo.Msg.IssueState Extends (Ens.MessageBody, %JSON.Adaptor)
{

Property status As %String;

Property resolutionType As %String(%JSONNULL = 1);

Property resolutionUser As %String(%JSONNULL = 1);

Property processName As %String;

}
