/// Supplier shipments against the date they are expected. SCO's own cube has no level that takes the as-of date, the
/// tolerance or a carrier's new estimate.
/// Kept current by the production item Cube Refresh.
Class CrunchCo.Cube.SupplyShipments Extends %DeepSee.CubeDefinition [ DependsOn = (SC.Data.SupplyShipment, CrunchCo.Levels) ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="CCSupplyShipments" displayName="Supply shipments" description="Shipments from suppliers, against the expected and the promised arrival" sourceClass="SC.Data.SupplyShipment" countMeasureName="%COUNT" defaultListing="CCSupplyShipmentsListing">
  <dimension name="arrival" displayName="Against the expected arrival" hasAll="false">
    <hierarchy name="H1"><level name="arrival" sourceExpression="##class(CrunchCo.Levels).Shipment(%source.actualTimeOfArrival, %source.cancelledDateTime, %source.updatedEta, %source.estimatedTimeOfArrival)" nullReplacement="None"/></hierarchy>
  </dimension>
  <dimension name="promised" displayName="Against the promised arrival" hasAll="false">
    <hierarchy name="H1"><level name="promised" sourceExpression="##class(CrunchCo.Levels).Shipment(%source.actualTimeOfArrival, %source.cancelledDateTime, &quot;&quot;, %source.committedTimeOfArrival)" nullReplacement="None"/></hierarchy>
  </dimension>
  <dimension name="supplier" displayName="Supplier" hasAll="false">
    <hierarchy name="H1"><level name="supplier" sourceProperty="supplierId" nullReplacement="None"/></hierarchy>
  </dimension>
  <dimension name="carrier" displayName="Carrier" hasAll="false">
    <hierarchy name="H1"><level name="carrier" sourceProperty="carrierId" nullReplacement="None"/></hierarchy>
  </dimension>
  <listing name="CCSupplyShipmentsListing" listingType="table" fieldList="uid,supplierId,carrierId,estimatedTimeOfArrival,updatedEta,committedTimeOfArrival"/>
</cube>
}

}
