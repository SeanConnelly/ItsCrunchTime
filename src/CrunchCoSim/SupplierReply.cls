/// How each supplier answers each kind of question. Loaded from src/dataset/supplier_replies.csv.
Class CrunchCoSim.SupplierReply Extends %Persistent
{

Property SupplierId As %String [ Required ];

/// ShipDate: when will a late order line ship? BringForward: can a line ship by an earlier day?
Property Question As %String(VALUELIST = ",ShipDate,BringForward") [ Required ];

Property Replies As %Boolean [ Required ];

/// The day in the reply. Empty: the day that was asked for.
Property ShipDate As %Date;

Index ByQuestion On (SupplierId, Question) [ Unique ];

}
