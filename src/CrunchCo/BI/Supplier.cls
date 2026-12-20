/// For a reporting tool: each supplier, and the number to call when it takes requests by telephone only.
Class CrunchCo.BI.Supplier [ ClassType = view, DependsOn = CrunchCo.BI.Functions, Not ProcedureBlock, SqlTableName = Supplier, ViewQuery = {
select %EXACT(uid) as SupplierId, %EXACT(name) as Supplier, CrunchCo_BI.Telephone(uid) as Telephone, CrunchCo_BI.Today() as CountedFor from SC_Data.Supplier
} ]
{

}
