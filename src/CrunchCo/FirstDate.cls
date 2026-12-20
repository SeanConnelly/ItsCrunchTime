Include %occStatus

/// The dates a purchase order line was first placed with. SCO's line holds one ship date and one delivery date; when a
/// supplier gives a new date, <class>CrunchCo.Operation.OrderRecords</class> writes it there and keeps the first ones here,
/// so a line stays late against the date first asked for.
/// sco-lint allow R01: a custom attribute on SC.Data.PurchaseOrderLine cannot be removed again; not without the owner's say
Class CrunchCo.FirstDate Extends %Persistent
{

Property lineId As %String(MAXLEN = 128) [ Required ];

Property shipBy As %String(MAXLEN = 19);

Property deliverBy As %String(MAXLEN = 19);

Index ByLine On lineId [ Unique ];

/// Keep the line's dates, once: a later change keeps the first ones.
/// A line without dates of its own has its order's.
ClassMethod Keep(lineId As %String) As %Status
{
    if ..ByLineExists(lineId) return $$$OK
    &sql(select isnull(l.requestedShipDate, o.requestedShipDate), isnull(l.requestedDeliveryDate, o.requestedDeliveryDate) into :shipBy, :deliverBy
         from SC_Data.PurchaseOrderLine l join SC_Data.PurchaseOrder o on o.uid = l.purchaseOrderId where l.uid = :lineId)
    if SQLCODE return $$$ERROR($$$SQLCode, SQLCODE, $get(%msg))
    set first = ..%New(), first.lineId = lineId, first.shipBy = shipBy, first.deliverBy = deliverBy
    return first.%Save()
}

}
