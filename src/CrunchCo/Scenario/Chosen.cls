Include %occStatus

/// What was chosen in a resolved Scenario Analysis run, for the call action.
Class CrunchCo.Scenario.Chosen
{

/// Fill the call action's context: value (the order line, or which lines), and what each change needs.
ClassMethod Read(runId As %String, contextId As %String, context As Ens.BP.Context) As %Status
{
    &sql(select resolution into :snapshotId from SC_Core_Analytics_SAM_Data.ScenarioAnalysis where uid = :runId)
    if SQLCODE return $$$ERROR($$$GeneralError, "No Scenario Analysis run "_runId)
    set forward = (context.rule = "CCBringForward"), product = ..Input(contextId, "productId")
    set context.value = ..Input(contextId, $select(forward: "lineId", 1: "choice"), snapshotId)
    if context.value = "" return $$$ERROR($$$GeneralError, "Nothing was chosen in the run "_runId)
    if 'forward {
        set context.lines = ##class(%ListOfDataTypes).%New(), still = ..Still(snapshotId, product, context.value)
        for i = 1:1:$listlength(still) { do context.lines.Insert($list(still, i)) }
        return $$$OK
    }
    set line = ##class(CrunchCo.Facts).OrderLine(context.value), context.process = ..ProcessOf("CCComponentShort")
    set context.supplierId = line.supplierId, context.component = line.name, context.units = line.units
    set context.shipBy = ##class(CrunchCo.Scenario.Shortage).ShipBy(line.lineId, ..Input(contextId, "needBy"))
    &sql(select top 1 uid into :issueUid from SC_Data.Issue where triggerObjectId = 'CCComponentShort' and impactedObjectId = :product order by ID desc)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    set context.issueUid = $get(issueUid)
    return $$$OK
}

/// The order lines that were tried in a possibility and can still be cancelled: the records may have changed since.
ClassMethod Still(snapshotId As %String, productId As %String, choice As %String) As %List
{
    set now = ##class(CrunchCo.OrderAdvice).Lines(productId, ##class(CrunchCo.Scenario.Excess).Actions(choice)), list = ""
    set rows = ##class(CrunchCo.Projection).Query("", "select value from SC_Core_Analytics_SAM_Data.ContextParameter where snapshotId = ? and parameterName %STARTSWITH ?", snapshotId, "line")
    while rows.%Next() { if $listfind(now, rows.%Get("value")) set list = list_$listbuild(rows.%Get("value")) }
    return list
}

/// An input of the run, or of one of its possibilities.
ClassMethod Input(contextId As %String, name As %String, snapshotId As %String = "") As %String [ Private ]
{
    set value = ""
    if snapshotId = "" {
        &sql(select value into :value from SC_Core_Analytics_SAM_Data.ContextParameter where contextId = :contextId and parameterName = :name and snapshotId is null)
    } else {
        &sql(select value into :value from SC_Core_Analytics_SAM_Data.ContextParameter where contextId = :contextId and parameterName = :name and snapshotId = :snapshotId)
    }
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return value
}

/// The process that analyses a KPI's issues.
ClassMethod ProcessOf(kpi As %String) As %String
{
    &sql(select analysisService into :process from SC_Core_Analytics_KPI.KpiDefinition where name = :kpi)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return $get(process)
}

}
