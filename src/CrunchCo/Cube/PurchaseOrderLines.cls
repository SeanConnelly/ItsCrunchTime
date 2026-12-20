/// Purchase order lines against the date the supplier is to ship them. SCO has no cube over them.
/// Kept current by the production item Cube Refresh.
Class CrunchCo.Cube.PurchaseOrderLines Extends %DeepSee.CubeDefinition [ DependsOn = (SC.Data.PurchaseOrderLine, CrunchCo.Levels) ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="CCPurchaseOrderLines" displayName="Purchase order lines" description="Purchase order lines, against the day the supplier is to ship them" sourceClass="SC.Data.PurchaseOrderLine" countMeasureName="%COUNT" defaultListing="CCPurchaseOrderLinesListing">
  <dimension name="state" displayName="Against the ship date" hasAll="false">
    <hierarchy name="H1"><level name="state" sourceExpression="##class(CrunchCo.Levels).PurchaseLine(%source.uid, %source.purchaseOrderId, %source.quantity, %source.requestedShipDate, %source.status)" nullReplacement="None"/></hierarchy>
  </dimension>
  <dimension name="supplier" displayName="Supplier" hasAll="false">
    <hierarchy name="H1"><level name="supplier" sourceExpression="##class(CrunchCo.Levels).Supplier(%source.purchaseOrderId)" nullReplacement="None"/></hierarchy>
  </dimension>
  <dimension name="component" displayName="Component" hasAll="false">
    <hierarchy name="H1"><level name="component" sourceProperty="productId" nullReplacement="None"/></hierarchy>
  </dimension>
  <measure name="units" sourceProperty="quantity" aggregate="SUM" type="integer"/>
  <listing name="CCPurchaseOrderLinesListing" listingType="table" fieldList="uid,purchaseOrderId,productId,quantity,requestedShipDate,status"/>
</cube>
}

}
