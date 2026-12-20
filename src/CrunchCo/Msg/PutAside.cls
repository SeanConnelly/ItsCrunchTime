/// Put an issue aside until a day, with a reason.
Class CrunchCo.Msg.PutAside Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property IssueUid As %String(%JSONFIELDNAME = "issue", MAXLEN = 64);

/// The day to look again, as YYYY-MM-DD.
Property Until As %String(%JSONFIELDNAME = "until", MAXLEN = 10);

Property Reason As %String(%JSONFIELDNAME = "reason", MAXLEN = 100);

Property DecidedBy As %String(MAXLEN = 64);

}
