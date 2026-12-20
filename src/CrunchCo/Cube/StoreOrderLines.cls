/// Store order lines: shipped, late, sent on a second shipment, and value shipped. SCO's own cube over order lines has
/// none of these levels.
/// Kept current by the production item Cube Refresh.
Class CrunchCo.Cube.StoreOrderLines Extends %DeepSee.CubeDefinition [ DependsOn = (SC.Data.SalesOrderLine, CrunchCo.Levels) ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="CCStoreOrderLines" displayName="Store order lines" description="Store order lines, against the committed ship date" sourceClass="SC.Data.SalesOrderLine" countMeasureName="%COUNT" defaultListing="CCStoreOrderLinesListing">
  <dimension name="state" displayName="Against the committed ship date" hasAll="false">
    <hierarchy name="H1"><level name="state" sourceExpression="##class(CrunchCo.Levels).StoreLine(%source.uid, %source.salesOrderId, %source.quantity)" nullReplacement="None"/></hierarchy>
  </dimension>
  <dimension name="firstTime" displayName="Shipped first time" hasAll="false">
    <hierarchy name="H1"><level name="firstTime" sourceExpression="##class(CrunchCo.Levels).FirstTime(%source.uid, %source.salesOrderId)" nullReplacement="None"/></hierarchy>
  </dimension>
  <dimension name="basket" displayName="Basket" hasAll="false">
    <hierarchy name="H1"><level name="basket" sourceProperty="productId" nullReplacement="None"/></hierarchy>
  </dimension>
  <dimension name="store" displayName="Store" hasAll="false">
    <hierarchy name="H1"><level name="store" sourceExpression="##class(CrunchCo.Levels).Store(%source.salesOrderId)" nullReplacement="None"/></hierarchy>
  </dimension>
  <measure name="baskets" sourceProperty="quantity" aggregate="SUM" type="integer"/>
  <measure name="lateOrders" sourceExpression="##class(CrunchCo.Levels).CountsLateOrder(%source.uid, %source.salesOrderId, %source.quantity)" aggregate="SUM" type="integer"/>
  <measure name="valueShipped" sourceExpression="##class(CrunchCo.Levels).ValueShipped(%source.uid, %source.quantity, %source.value)" aggregate="SUM" type="number"/>
  <listing name="CCStoreOrderLinesListing" listingType="table" fieldList="uid,salesOrderId,productId,quantity"/>
</cube>
}

}
