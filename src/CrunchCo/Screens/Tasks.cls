Include %occStatus

/// What the Issues screen shows: every issue of the solution's KPIs with its latest analysis and the record it is about.
/// The screen groups them into problems and puts them into words. Read only: a decision goes to SCO's own API.
Class CrunchCo.Screens.Tasks
{

ClassMethod Read() As %DynamicObject
{
    set out = ..Frame(), out.issues = [], out.who = ..Who()
    set out.outbound = ##class(CrunchCo.Screens.Dashboard).Shipments("SalesShipment"), out.inbound = ##class(CrunchCo.Screens.Dashboard).Shipments("SupplyShipment")
    set rows = ..Run("select i.uid, %EXACT(k.name) as kpi, i.impactedObjectId as record, i.status, i.severity, i.urgency, i.resolutionNote as note, case when i.status = 'closed' then i.lastUpdatedTime end as closedAt, a.ID as analysis, a.status as analysisStatus, a.rootCauseAnalysis as cause, a.impactAnalysis as impact, a.supportingData as finding, a.lastUpdatedTime as changedAt, t.%RoleName as askedRole from SC_Data.Issue i join SC_Core_Analytics_KPI.KpiDefinition k on %SQLUPPER(k.name) = %SQLUPPER(i.triggerObjectId) left join SC_Core_Data_Internal.IssueAnalysis a on a.ID = (select max(b.ID) from SC_Core_Data_Internal.IssueAnalysis b where b.issueId = i.ID) left join EnsLib_Workflow.TaskResponse t on t.ID = a.workflowId where k.analysisService in (select Name from Ens_Config.Item where Production = ?) order by i.severity, i.urgency, i.ID", ##class(CrunchCo.Settings).#PRODUCTION)
    while rows.%Next() {
        set issue = {"uid":(rows.%Get("uid")), "kpi":(rows.%Get("kpi")), "status":(rows.%Get("status")), "analysis":(rows.%Get("analysisStatus")), "severity":(rows.%Get("severity")), "urgency":(rows.%Get("urgency")),
            "cause":(rows.%Get("cause")), "impact":(rows.%Get("impact")), "note":(..Note(rows.%Get("note"))), "closedAt":(..AsOf(rows.%Get("closedAt"))), "changedAt":(..AsOf(rows.%Get("changedAt"))), "role":(rows.%Get("askedRole")), "finding":{}, "options":[]}
        if rows.%Get("finding") '= "" set issue.finding = ##class(%DynamicObject).%FromJSON(rows.%Get("finding"))
        if rows.%Get("analysis") '= "" set issue.options = ..Options(rows.%Get("analysis"))
        set issue.record = $classmethod("CrunchCo.Screens.Records", issue.kpi, rows.%Get("record"))
        do out.issues.%Push(issue)
    }
    set out.systems = ##class(CrunchCo.Screens.Connections).Failing()
    return out
}

/// The comment a person gave. When there was none, SCO writes a sentence of its own, which is not a comment.
ClassMethod Note(text As %String) As %String
{
    return $select($extract(text, 1, 32) = "Issue closed through workflow ui": "", 1: text)
}

/// A time SCO stamped. SCO uses the system date. When the day is fixed by a setting, it is always that day for the solution,
/// also on the days after the install, so everything SCO did was done on it.
ClassMethod AsOf(at As %String) As %String
{
    if at = "" return ""
    return $select(##class(CrunchCo.Settings).Get("AsOfDate") = "": $extract(at, 1, 10), 1: ##class(CrunchCo.Clock).Date())_" "_$extract(at, 12, 16)
}

/// What every screen needs: the day, the time, who is signed in and the roles they have. A role is listed once, also when
/// the person is a member of it under two spellings of the user name (SuperUser and superuser).
ClassMethod Frame() As %DynamicObject
{
    set out = {"asOf":(##class(CrunchCo.Clock).Date()), "readAt":($extract(##class(CrunchCo.Clock).Now(), 12, 16)), "shelfDays":(##class(CrunchCo.Settings).Get("ShelfDays")), "toleranceDays":(##class(CrunchCo.Settings).Get("ToleranceDays")), "shortageDays":(##class(CrunchCo.Settings).Get("ShortageWindowDays")), "user":($username), "roles":[]}
    set roles = ..Run("select i.Name as name from Ens_Config.Item i where i.Production = ? and i.ClassName = ? and exists (select 1 from EnsLib_Workflow.RoleMembership m where m.RoleName = i.Name and %SQLUPPER(m.UserName) = %SQLUPPER(?)) order by i.ID", ##class(CrunchCo.Settings).#PRODUCTION, "EnsLib.Workflow.Operation", $username)
    while roles.%Next() { do out.roles.%Push(roles.%Get("name")) }
    return out
}

/// Has the person signed in this role?
ClassMethod HasRole(askedRole As %String) As %Boolean
{
    set user = $username
    &sql(select count(*) into :n from EnsLib_Workflow.RoleMembership where RoleName = :askedRole and %SQLUPPER(UserName) = %SQLUPPER(:user))
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return n > 0
}

/// The role an issue is waiting for, or "" when it waits for nobody.
ClassMethod RoleAsked(issueUid As %String) As %String
{
    &sql(select t.%RoleName into :askedRole from SC_Data.Issue i join SC_Core_Data_Internal.IssueAnalysis a on a.issueId = i.ID join EnsLib_Workflow.TaskResponse t on t.ID = a.workflowId
         where i.uid = :issueUid and i.status = 'workflow' and t.TaskStatus_IsComplete = 0)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return $get(askedRole)
}

ClassMethod Options(analysisId As %String) As %DynamicArray [ Private ]
{
    set out = [], analysis = ##class(SC.Core.Data.Internal.IssueAnalysis).%OpenId(analysisId, , .sc), key = ""
    if '$isobject(analysis) $$$ThrowStatus(sc)
    for {
        set option = analysis.scenarios.GetNext(.key)
        quit:key=""
        set data = ##class(%DynamicObject).%FromJSON($select(option.supportingData = "": "{}", 1: option.supportingData))
        set data.number = option.optionNumber, data.name = option.optionName, data.does = option.description
        do data.%Set("recommended", +option.recommended, "boolean"), out.%Push(data)
    }
    return out
}

/// Who is asked, by kind of problem: the lookup table WhoIsAsked.
ClassMethod Who() As %DynamicObject
{
    set out = {}, rows = ..Run("select KeyName, DataValue from Ens_Util.LookupTable where TableName = ?", "WhoIsAsked")
    while rows.%Next() { do out.%Set(rows.%Get("KeyName"), rows.%Get("DataValue")) }
    return out
}

ClassMethod Run(sql As %String, args...) As %SQL.StatementResult
{
    set rows = ##class(%SQL.Statement).%ExecDirect(, sql, args...)
    if rows.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$SQLCode, rows.%SQLCODE, rows.%Message))
    return rows
}

/// Every row of a query as objects.
ClassMethod List(sql As %String, args...) As %DynamicArray
{
    set out = [], rows = ..Run(sql, args...), columns = rows.%GetMetadata().columns
    while rows.%Next() {
        set row = {}
        for i = 1:1:columns.Count() {
            set value = rows.%GetData(i), name = columns.GetAt(i).label
            do row.%Set(name, $select($isvalidnum(value) && (value = +value): +value, 1: value))
        }
        do out.%Push(row)
    }
    return out
}

}
