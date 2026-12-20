/// Wait until a day, or for some minutes, then analyse the issue again.
Class CrunchCo.Msg.Recheck Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property IssueUid As %String(MAXLEN = 64);

Property ProcessName As %String(MAXLEN = 64);

/// The day to look again, as YYYY-MM-DD.
Property Until As %String(MAXLEN = 10);

/// Or the minutes to wait: an outside system that did not answer is asked again the same day.
Property Minutes As %Integer;

/// What is being waited for, as shown on the Issues screen.
Property Reason As %String(MAXLEN = 128);

}
