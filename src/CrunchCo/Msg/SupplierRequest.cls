/// A question to a supplier about one order line. One file is written for each.
/// <p>These messages and their replies (<class>CrunchCo.Msg.SupplierReply</class>) are the response history of a supplier.</p>
Class CrunchCo.Msg.SupplierRequest Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property LineId As %String(%JSONFIELDNAME = "orderLine", MAXLEN = 64);

Property SupplierId As %String(%JSONFIELDNAME = "supplier", MAXLEN = 64);

Property Component As %String(%JSONFIELDNAME = "component", MAXLEN = 128);

Property Units As %Integer(%JSONFIELDNAME = "units");

/// ShipDate: when will it ship? BringForward: can it ship by the date given?
Property Ask As %String(%JSONFIELDNAME = "ask", MAXLEN = 32);

/// The ship date asked for, or the one that has passed.
Property ShipBy As %String(%JSONFIELDNAME = "shipBy", MAXLEN = 10);

/// When it was asked, and by when a reply is needed.
Property AskedAt As %String(%JSONFIELDNAME = "askedAt", MAXLEN = 19);

Property ReplyBy As %String(%JSONFIELDNAME = "replyBy", MAXLEN = 19);

/// The issue to analyse again when the supplier has replied or its time is up.
Property IssueUid As %String(MAXLEN = 64);

Property ProcessName As %String(MAXLEN = 64);

Property Reason As %String(MAXLEN = 128);

/// Given back by the supplier in its reply. Blank until the question has been sent.
Property Reference As %String(%JSONFIELDNAME = "reference", MAXLEN = 256);

Index ByLine On LineId;

}
