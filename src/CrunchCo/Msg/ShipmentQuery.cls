/// To a carrier: where is this shipment?
Class CrunchCo.Msg.ShipmentQuery Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

/// The shipper's reference: the shipment's record in SCO.
Property Reference As %String(%JSONFIELDNAME = "reference", MAXLEN = 64);

}
