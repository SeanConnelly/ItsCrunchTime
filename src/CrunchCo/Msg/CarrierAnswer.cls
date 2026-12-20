/// From a carrier: what it knows of a shipment.
Class CrunchCo.Msg.CarrierAnswer Extends (Ens.Response, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

/// InTransit, Delivered or Problem. Blank when the carrier has no record of it.
Property Status As %String(%JSONFIELDNAME = "status", MAXLEN = 32);

Property DeliveredAt As %String(%JSONFIELDNAME = "deliveredAt", MAXLEN = 32);

Property SignedBy As %String(%JSONFIELDNAME = "signedBy", MAXLEN = 64);

/// The carrier's own estimate of arrival.
Property Estimate As %String(%JSONFIELDNAME = "estimate", MAXLEN = 32);

Property LastScanAt As %String(%JSONFIELDNAME = "lastScanAt", MAXLEN = 32);

Property LastScanPlace As %String(%JSONFIELDNAME = "lastScanPlace", MAXLEN = 64);

}
