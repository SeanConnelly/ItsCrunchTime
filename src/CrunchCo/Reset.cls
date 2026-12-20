Include (%occStatus, Ensemble)

/// Puts the test environment back to the day it was installed. Not for a live site: it deletes every issue.
/// <p><method>Keep</method>, run by the installer, copies the fields the solution writes. <method>Restore</method> writes
/// them back, removes the records the solution added, and lets SCO raise the issues again at its next run.</p>
Class CrunchCo.Reset
{

/// The fields of SCO's records the solution writes. Nothing else in SCO's data is changed.
ClassMethod Fields() As %DynamicObject
{
    set shipment = ["status", "actualTimeOfArrival", "updatedEta", "cancelledDateTime", "trackingStatus"]
    return {"SalesShipment":(shipment), "SupplyShipment":(shipment), "PurchaseOrderLine":["status", "requestedShipDate", "requestedDeliveryDate"], "ProductInventory":["status", "quantity"]}
}

/// Copy the fields of every record. Done once, by the installer; a copy that exists is kept.
ClassMethod Keep() As %Status
{
    if $data(^CrunchCo.Installed) return $$$OK
    set tables = ..Fields().%GetIterator()
    while tables.%GetNext(.table, .fields) {
        set rows = ..Rows(table, fields)
        while rows.%Next() { set copy(table, rows.%Get("uid")) = ..Values(rows, fields) }
    }
    // kept in one step, so that a run stopped part way leaves no copy at all
    merge ^CrunchCo.Installed = copy
    return $$$OK
}

/// Back to the installed state, on the day <var>asOfDate</var>.
ClassMethod Restore(asOfDate As %String) As %Status
{
    if '$data(^CrunchCo.Installed) return $$$ERROR($$$GeneralError, "There is no copy of the installed state")
    set sc = $$$OK
    if ##class(Ens.Director).IsProductionRunning() set sc = ##class(Ens.Director).StopProduction(30, 1)
    if $$$ISERR(sc) return sc
    set sc = ##class(Ens.Director).CleanProduction()
    if $$$ISERR(sc) return sc
    set sc = ##class(CrunchCo.Settings).Set("AsOfDate", asOfDate)
    if $$$ISERR(sc) return sc
    // the processes, tasks, issues and records added since
    do ..Remove("CrunchCo_Process")
    set sc = ##class(Ens.MessageHeader).Purge(.messages, 0, 0, 1)
    if $$$ISERR(sc) return sc
    set sc = ##class(Ens.Util.Log).Purge(.events, 0)
    if $$$ISERR(sc) return sc
    do ..Remove("CrunchCo_Msg")
    for table = "EnsLib_Workflow.TaskResponse", "SC_Core_Data_Internal.IssueAnalysis", "SC_Data.Issue", "SC_Data.ShipmentTracking", "SC_Data.SCException", "CrunchCo.HumidityReading", "CrunchCo.FirstDate", "CrunchCoSim.Log" { do ..Run("delete from "_table) }
    kill ^CrunchCoSim.Outage
    set changed = 0, tables = ..Fields().%GetIterator()
    while tables.%GetNext(.table, .fields) {
        set rows = ..Rows(table, fields), sql = ""
        for i = 0:1:fields.%Size() - 1 { set sql = sql_$listbuild(fields.%Get(i)_" = ?") }
        while rows.%Next() {
            set was = $get(^CrunchCo.Installed(table, rows.%Get("uid")))
            if (was = "") || (was = ..Values(rows, fields)) continue
            kill args
            set args = $listlength(was) + 1, args(args) = rows.%Get("uid")
            for i = 1:1:$listlength(was) { set args(i) = $list(was, i) }
            do ..Run("update SC_Data."_table_" set "_$listtostring(sql, ", ")_" where uid = ?", args...)
            set changed = changed + 1
        }
    }
    write "reset: ", changed, " records restored", !
    set sc = ##class(CrunchCo.Cubes).RefreshIfChanged(.facts)
    if $$$ISERR(sc) return sc
    write "reset: ", facts, " cube facts refreshed", !
    return ##class(Ens.Director).StartProduction(##class(CrunchCo.Settings).#PRODUCTION)
}

ClassMethod Rows(table As %String, fields As %DynamicArray) As %SQL.StatementResult [ Private ]
{
    set list = ""
    for i = 0:1:fields.%Size() - 1 { set list = list_$listbuild(fields.%Get(i)) }
    return ..Run("select uid, "_$listtostring(list, ", ")_" from SC_Data."_table)
}

ClassMethod Values(row As %SQL.StatementResult, fields As %DynamicArray) As %List [ Private ]
{
    set values = ""
    for i = 0:1:fields.%Size() - 1 { set values = values_$listbuild(row.%Get(fields.%Get(i))) }
    return values
}

/// Empty every table of a schema.
ClassMethod Remove(schema As %String) [ Private ]
{
    set tables = ..Run("select table_schema, table_name from information_schema.tables where (table_schema = ? or table_schema %STARTSWITH ?) and table_type = ?", schema, schema_"_", "BASE TABLE")
    while tables.%Next() { do ..Run("delete from """_tables.%Get("table_schema")_""".""" _tables.%Get("table_name")_"""") }
}

ClassMethod Run(sql As %String, args...) As %SQL.StatementResult [ Private ]
{
    set rows = ##class(%SQL.Statement).%ExecDirect(, sql, args...)
    if rows.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$SQLCode, rows.%SQLCODE, rows.%Message))
    return rows
}

}
