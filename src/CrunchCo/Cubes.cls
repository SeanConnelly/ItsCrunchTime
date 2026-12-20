Include %occStatus

/// Upkeep of the cubes in package CrunchCo.Cube.
/// <p>Why it exists: SCO's scheduled SynchCube refreshes SCO's own cubes only (proved 16 Dec 2026: a delivery
/// written to a sales shipment reached SalesShipmentCube at the next run and never reached ours). The levels of
/// our cubes also depend on other records and on settings (the as-of date, the tolerances), which a
/// synchronise by changed source record cannot see.</p>
/// <p><method>Refresh</method> works out, for every record of every cube, the values the cube would hold, and
/// re-processes only the facts whose values changed (and removes facts whose record is gone). A cube is never
/// emptied, so SCO's KPI step can run at any moment and never sees a cube half built. The values last processed
/// are remembered in ^CrunchCo.CubeState (working state, not configuration; safe to kill: the next refresh then
/// processes every fact once). The production item Cube Refresh (<class>CrunchCo.Service.CubeRefresh</class>)
/// calls it; <method>Build</method> is for the installer, before any KPI exists.</p>
Class CrunchCo.Cubes
{

/// The names of our cubes: every compiled cube class in package CrunchCo.Cube.
ClassMethod Names() As %List
{
    set list = ""
    set rs = ##class(%SQL.Statement).%ExecDirect(, "select Name from %Dictionary.CompiledClass where Name %STARTSWITH 'CrunchCo.Cube.' and PrimarySuper [ '~%DeepSee.CubeDefinition~' order by Name")
    while rs.%Next() { set list = list_$listbuild($classmethod(rs.%Get("Name"), "%GetCubeName")) }
    return list
}

/// Build from nothing each cube that holds no facts, or whose class was compiled since. Only for the installer: a cube is empty while it is built.
ClassMethod Build() As %Status
{
    set names = ..Names(), sc = ##class(CrunchCo.OrderRules).Refresh()
    if $$$ISERR(sc) return sc
    for i = 1:1:$listlength(names) {
        set cube = $list(names, i)
        if ($get(^CrunchCo.CubeState(cube)) = ..Version(cube)) && ##class(%DeepSee.Utils).%GetCubeFactCount(cube) continue
        kill ^CrunchCo.CubeState(cube)
        set sc = ##class(%DeepSee.Utils).%BuildCube(cube, 1, 0)
        if $$$ISERR(sc) quit
        set ^CrunchCo.CubeState(cube) = ..Version(cube)
    }
    return sc
}

/// When the class of a cube was compiled. IRIS empties a cube when its class is compiled, so what is remembered of its
/// facts holds for one version only.
ClassMethod Version(cube As %String) As %String
{
    set name = "CrunchCo.Cube."_$extract(cube, $length("CC") + 1, *)
    return ##class(%Dictionary.CompiledClass).%OpenId(name).TimeChanged
}

/// One text that changes whenever something a cube depends on may have changed: the settings, the day, and the
/// row count and latest change time of every table the cube callbacks read.
ClassMethod Signature() As %String
{
    set sig = $zdate(##class(CrunchCo.Clock).Today(), 3), names = ..Names()
    for i = 1:1:$listlength(names) { set sig = sig_"|"_..Version($list(names, i)) }
    for name = "ToleranceDays", "ShortageWindowDays", "NewGoodsDays", "ShelfDays", "SaveWindowDays" {
        set sig = sig_"|"_##class(CrunchCo.Settings).Get(name)
    }
    for table = "Product", "BOM", "InventoryThreshold", "ProductInventory", "DemandPlan", "SalesOrder", "SalesOrderLine", "SalesShipment", "SalesShipmentLine", "PurchaseOrder", "PurchaseOrderLine", "SupplyShipment", "SupplyShipmentLine", "SCException" {
        set rs = ##class(%SQL.Statement).%ExecDirect(, "select count(*) as n, max(lastUpdatedTime) as t from SC_Data."_table)
        if rs.%SQLCODE < 0 { set sig = sig_"|"_table_":"_rs.%SQLCODE } elseif rs.%Next() { set sig = sig_"|"_rs.%Get("n")_":"_rs.%Get("t") }
    }
    return sig
}

/// Bring the cubes up to date when something they depend on has changed since the last time.
ClassMethod RefreshIfChanged(Output changed As %Integer) As %Status
{
    set changed = 0, now = ..Signature()
    if now = $get(^CrunchCo.CubeState) return $$$OK
    // the level of a component depends on the advice on its order lines
    set advised = ##class(CrunchCo.OrderRules).Refresh(), sc = ..Refresh(.changed)
    if $$$ISERR(advised) return advised
    if $$$ISOK(sc) set ^CrunchCo.CubeState = now
    return sc
}

/// The records that meet a KPI now: meets(uid). Runs the KPI's own conditions on its cube.
ClassMethod Meets(kpiName As %String, Output meets) As %Status
{
    kill meets
    &sql(select ID into :id from SC_Core_Analytics_KPI.KpiDefinition where name = :kpiName)
    if SQLCODE return $$$ERROR($$$GeneralError, "No KPI "_kpiName)
    set kpi = ##class(SC.Core.Analytics.KPI.KpiDefinition).%OpenId(id, , .sc)
    if $$$ISERR(sc) return sc
    set mdx = "DRILLTHROUGH SELECT FROM ["_kpi.deepseeKpiSpec.cube_"]", key = ""
    for {
        set condition = kpi.deepseeKpiSpec.kpiConditions.GetNext(.key)
        quit:key=""
        set mdx = mdx_" %FILTER "_condition
    }
    set rows = ##class(%DeepSee.ResultSet).%New()
    set sc = rows.%PrepareMDX(mdx_" RETURN uid")
    if $$$ISOK(sc) set sc = rows.%Execute()
    if $$$ISERR(sc) return sc
    set sc = rows.%GetListingResultSet(.list)
    if $$$ISERR(sc) return sc
    while list.%Next() { set meets(list.%Get("uid")) = "" }
    return $$$OK
}

/// Bring every cube up to date in place. One refresh runs at a time.
/// <var>changed</var> returns the number of facts processed or removed.
ClassMethod Refresh(Output changed As %Integer) As %Status
{
    set changed = 0, sc = $$$OK, names = ..Names()
    lock +^CrunchCo.CubeState:300
    if '$test return $$$ERROR($$$GeneralError, "Another cube refresh has been running for five minutes")
    for i = 1:1:$listlength(names) {
        set sc = ..RefreshCube($list(names, i), .n)
        set changed = changed + $get(n)
        if $$$ISERR(sc) quit
    }
    lock -^CrunchCo.CubeState
    return sc
}

/// One cube: see <method>Refresh</method>.
ClassMethod RefreshCube(cube As %String, Output changed As %Integer) As %Status [ Private ]
{
    set changed = 0
    set model = ##class(%DeepSee.Utils).%GetModel(cube, .sc)
    if $$$ISERR(sc) return sc
    if $get(^CrunchCo.CubeState(cube)) '= ..Version(cube) kill ^CrunchCo.CubeState(cube) set ^CrunchCo.CubeState(cube) = ..Version(cube)
    // what the cube reads from a record: its source properties and its source expressions
    set (props, exprs) = ""
    for d = 1:1:model.dimensions.Count() {
        set dim = model.dimensions.GetAt(d)
        for h = 1:1:dim.hierarchies.Count() {
            set hier = dim.hierarchies.GetAt(h)
            for l = 1:1:hier.levels.Count() { do ..Reads(hier.levels.GetAt(l), .props, .exprs) }
        }
    }
    for m = 1:1:model.measures.Count() { do ..Reads(model.measures.GetAt(m), .props, .exprs) }
    set table = ##class(%Dictionary.CompiledClass).%OpenId(model.sourceClass).SqlQualifiedNameQ
    set rs = ##class(%SQL.Statement).%ExecDirect(, "select ID from "_table)
    if rs.%SQLCODE < 0 return $$$ERROR($$$SQLCode, rs.%SQLCODE, rs.%Message)
    while rs.%Next() {
        set id = rs.%Get("ID"), %sourceId = id, %source = $classmethod(model.sourceClass, "%OpenId", id), now = ""
        if '$isobject(%source) continue
        for p = 1:1:$listlength(props) { set now = now_$listbuild($property(%source, $list(props, p))) }
        for e = 1:1:$listlength(exprs) { set now = now_$listbuild($xecute("return "_$list(exprs, e))) }
        set seen(id) = ""
        if $get(^CrunchCo.CubeState(cube, id)) = now continue
        set sc = ##class(%DeepSee.Utils).%ProcessFact(cube, id)
        if $$$ISERR(sc) quit
        set ^CrunchCo.CubeState(cube, id) = now, changed = changed + 1
    }
    kill %source, %sourceId
    if $$$ISERR(sc) return sc
    // records that are gone
    set id = ""
    for {
        set id = $order(^CrunchCo.CubeState(cube, id))
        quit:id=""
        if $data(seen(id)) continue
        set sc = ##class(%DeepSee.Utils).%DeleteFact(cube, id)
        if $$$ISERR(sc) quit
        kill ^CrunchCo.CubeState(cube, id)
        set changed = changed + 1
    }
    return sc
}

/// Add what a level or measure reads to the lists.
ClassMethod Reads(element As %RegisteredObject, ByRef props As %List, ByRef exprs As %List) [ Private ]
{
    if element.sourceProperty '= "" set props = props_$listbuild(element.sourceProperty)
    // in a cube definition %source.%ID stands for the record's ID
    if element.sourceExpression '= "" set exprs = exprs_$listbuild($replace(element.sourceExpression, "%source.%ID", "%sourceId"))
}

}
