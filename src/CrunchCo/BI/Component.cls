/// For a reporting tool: each component of a basket, and whether stock and deliveries cover the need.
Class CrunchCo.BI.Component [ ClassType = view, DependsOn = CrunchCo.BI.Functions, Not ProcedureBlock, SqlTableName = Component, ViewQuery = {
select %EXACT(uid) as ComponentId, %EXACT(name) as Component, CrunchCo_BI.Cover(uid) as Cover, case CrunchCo_BI.Cover(uid) when 'Short' then 1 when 'Covered' then 2 else 3 end as CoverOrder from SC_Data.Product where uid in (select itemId from SC_Data.BOM)
} ]
{

}
