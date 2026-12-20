/// From a supplier: the date an order line will ship, or that the rest of it will not come.
Class CrunchCo.Msg.SupplierReply Extends (Ens.Response, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property Reference As %String(%JSONFIELDNAME = "reference", MAXLEN = 256);

Property ShipDate As %String(%JSONFIELDNAME = "shipDate", MAXLEN = 10);

/// When it came in.
Property RepliedAt As %String(%JSONINCLUDE = "none", MAXLEN = 19);

/// The supplier will not ship the rest of the line.
Property ClosedShort As %Boolean(%JSONFIELDNAME = "closedShort");

Index ByReference On Reference;

}
