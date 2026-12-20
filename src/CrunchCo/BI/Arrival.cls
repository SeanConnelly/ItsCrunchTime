/// For a reporting tool: each supplier shipment that has arrived. On time is the rule of the KPI CCSupplierOnTime: no more
/// than 8 hours after the time promised.
Class CrunchCo.BI.Arrival [ ClassType = view, DependsOn = CrunchCo.BI.Functions, Not ProcedureBlock, SqlTableName = Arrival, ViewQuery = {
select %EXACT(s.uid) as ShipmentId, %EXACT(s.supplierId) as SupplierId, cast(s.committedTimeOfArrival as date) as PromisedOn, cast(s.actualTimeOfArrival as date) as ArrivedOn, case when datediff('hour', s.committedTimeOfArrival, s.actualTimeOfArrival) <= 8 then 1 else 0 end as OnTime from SC_Data.SupplyShipment s where s.actualTimeOfArrival is not null
} ]
{

}
