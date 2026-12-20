/// For a reporting tool: every unit ordered and not received, by line. A line of a shipment on the way is due when the
/// carrier last expected it; a line not shipped is due when it was to ship. Value is at the price of the order line.
Class CrunchCo.BI.Outstanding [ ClassType = view, DependsOn = CrunchCo.BI.Functions, Not ProcedureBlock, SqlTableName = Outstanding, ViewQuery = {
select 'On the way' as Stage, %EXACT(s.uid) as Record, %EXACT(s.supplierId) as SupplierId, %EXACT(l.productId) as ComponentId, cast(isnull(s.updatedEta, s.estimatedTimeOfArrival) as date) as DueOn, l.quantityShipped as Units, l.quantityShipped * p.value / p.quantity as Value
from SC_Data.SupplyShipment s join SC_Data.SupplyShipmentLine l on l.supplyShipmentId = s.uid left join SC_Data.PurchaseOrderLine p on p.uid = l.purchaseOrderLineId
where s.actualTimeOfArrival is null and s.cancelledDateTime is null
union all
select 'Not shipped', %EXACT(l.uid), %EXACT(o.supplierId), %EXACT(l.productId), cast(isnull(l.requestedShipDate, o.requestedShipDate) as date), l.quantity - isnull((select sum(x.quantityShipped) from SC_Data.SupplyShipmentLine x where x.purchaseOrderLineId = l.uid), 0), (l.quantity - isnull((select sum(x.quantityShipped) from SC_Data.SupplyShipmentLine x where x.purchaseOrderLineId = l.uid), 0)) * l.value / l.quantity
from SC_Data.PurchaseOrderLine l join SC_Data.PurchaseOrder o on o.uid = l.purchaseOrderId
where o.orderStatus in ('OPEN', 'PARTIALSHIP') and (l.status is null or l.status <> 'CANCELLED') and l.quantity > isnull((select sum(x.quantityShipped) from SC_Data.SupplyShipmentLine x where x.purchaseOrderLineId = l.uid), 0)
} ]
{

}
