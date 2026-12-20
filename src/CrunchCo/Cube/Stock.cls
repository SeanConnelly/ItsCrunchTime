/// Lots by shelf life. SCO's own cube has a fixed seven-day "Expiring" level; stores need more than 21 days, a setting.
/// Kept current by the production item Cube Refresh.
Class CrunchCo.Cube.Stock Extends %DeepSee.CubeDefinition [ DependsOn = (SC.Data.ProductInventory, CrunchCo.Levels) ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="CCStock" displayName="Stock by shelf life" description="Lots on hand, by how long they can still ship to a store" sourceClass="SC.Data.ProductInventory" countMeasureName="%COUNT" defaultListing="CCStockListing">
  <dimension name="shelf" displayName="Shelf life" hasAll="false">
    <hierarchy name="H1"><level name="shelf" sourceExpression="##class(CrunchCo.Levels).Lot(%source.quantity, %source.expirationDate, %source.status)" nullReplacement="None"/></hierarchy>
  </dimension>
  <dimension name="component" displayName="Component" hasAll="false">
    <hierarchy name="H1"><level name="component" sourceProperty="productId" nullReplacement="None"/></hierarchy>
  </dimension>
  <measure name="units" sourceProperty="quantity" aggregate="SUM" type="integer"/>
  <listing name="CCStockListing" listingType="table" fieldList="uid,productId,siteLocationId,quantity,expirationDate,status"/>
</cube>
}

}
