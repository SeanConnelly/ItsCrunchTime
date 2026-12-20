/// Head office's decision on the short-dated stock of a component. The messages are the record of the decisions.
Class CrunchCo.Msg.HeadOfficeDecision Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property ComponentId As %String(%JSONFIELDNAME = "component", MAXLEN = 64);

/// Discount, Donate or WriteOff.
Property Decision As %String(%JSONFIELDNAME = "decision", MAXLEN = 32);

Property Note As %String(%JSONFIELDNAME = "comment", MAXLEN = 256);

Property DecidedBy As %String(MAXLEN = 64);

Property DecidedAt As %String(MAXLEN = 19);

}
