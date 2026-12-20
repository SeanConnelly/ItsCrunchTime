/// What the rule Shipment Verdict looks at.
Class CrunchCo.Rule.ShipmentFacts Extends %Persistent
{

/// Set by the rule engine: the process that asked.
Property %Process As Ens.BusinessProcess [ Transient ];

/// InTransit, Delivered or Problem, as the carrier says. Blank when it has no record.
Property Status As %String;

Property HasDeliveryTime As %Boolean;

/// Days until the carrier's estimate; -1 when it gives none.
Property DaysToEstimate As %Integer;

Property DaysWithoutScan As %Integer;

/// The setting No-scan days.
Property NoScanLimit As %Integer;

}
