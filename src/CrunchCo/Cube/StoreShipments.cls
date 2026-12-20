/// Store shipments against the committed arrival, or the carrier's new estimate when there is one.
/// Kept current by the production item Cube Refresh.
Class CrunchCo.Cube.StoreShipments Extends %DeepSee.CubeDefinition [ DependsOn = (SC.Data.SalesShipment, CrunchCo.Levels) ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="CCStoreShipments" displayName="Store shipments" description="Shipments to stores, against the committed arrival" sourceClass="SC.Data.SalesShipment" countMeasureName="%COUNT" defaultListing="CCStoreShipmentsListing">
  <dimension name="delivery" displayName="Against the committed arrival" hasAll="false">
    <hierarchy name="H1"><level name="delivery" sourceExpression="##class(CrunchCo.Levels).Shipment(%source.actualTimeOfArrival, %source.cancelledDateTime, %source.updatedEta, %source.committedTimeOfArrival)" nullReplacement="None"/></hierarchy>
  </dimension>
  <dimension name="store" displayName="Store" hasAll="false">
    <hierarchy name="H1"><level name="store" sourceProperty="customerId" nullReplacement="None"/></hierarchy>
  </dimension>
  <dimension name="carrier" displayName="Carrier" hasAll="false">
    <hierarchy name="H1"><level name="carrier" sourceProperty="carrierId" nullReplacement="None"/></hierarchy>
  </dimension>
  <listing name="CCStoreShipmentsListing" listingType="table" fieldList="uid,customerId,carrierId,actualShipDate,committedTimeOfArrival,updatedEta"/>
</cube>
}

}
