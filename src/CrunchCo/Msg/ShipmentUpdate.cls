/// Write to a shipment in SCO what its carrier said. A blank value leaves the field as it is.
Class CrunchCo.Msg.ShipmentUpdate Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

/// SalesShipment (to a store) or SupplyShipment (from a supplier).
Property Type As %String(MAXLEN = 32);

Property ShipmentId As %String(MAXLEN = 64);

Property Carrier As %String(MAXLEN = 64);

Property ArrivedAt As %String(MAXLEN = 32);

Property Estimate As %String(MAXLEN = 32);

/// The carrier cannot find it and it has been sent or ordered again.
Property GivenUp As %Boolean;

/// The carrier's answer in words, kept on the tracking record.
Property Text As %String(MAXLEN = 256);

}
