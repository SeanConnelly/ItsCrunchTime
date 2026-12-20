/// What the carriers know of each shipment that SCO has no delivery for. Loaded from src/dataset/carrier_tracking.csv.
Class CrunchCoSim.CarrierTracking Extends %Persistent
{

/// The shipment in SC_Data.SalesShipment or SC_Data.SupplyShipment.
Property ShipmentId As %String(MAXLEN = 64) [ Required ];

Property Carrier As %String [ Required ];

Property Outcome As %String(VALUELIST = ",Delivered,Lost") [ Required ];

/// The last scan of a lost shipment.
Property LastScanAt As %TimeStamp;

/// Where it was last scanned on the way.
Property LastScanPlace As %String;

/// The day it arrives. The carrier gives it as an estimate until the day has passed.
Property DeliveredAt As %TimeStamp;

Property SignedBy As %String;

Index ByShipment On ShipmentId [ Unique ];

}
