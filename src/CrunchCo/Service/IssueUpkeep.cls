Include Ensemble

/// Keeps SCO's issues and the workflow tasks in step with the records. Three things SCO does not do, and this service does:
/// <ul>
/// <li>an analysis whose process has asked a person is marked as waiting for them. SCO's own check
/// (SC.Core.Tasks.CheckIssueAnalysisStatus) looks at the first message of the process only, and ours ask an outside
/// system before they ask a person;</li>
/// <li>a closed issue whose record meets its KPI, with nothing pending, is reopened and analysed again;</li>
/// <li>an open workflow task of a closed issue is completed with the action "Withdrawn".</li>
/// </ul>
/// <p>It looks after bringing the cubes up to date, so an issue that was closed because its record has just changed is
/// not reopened by mistake.</p>
Class CrunchCo.Service.IssueUpkeep Extends Ens.BusinessService
{

Parameter ADAPTER = "Ens.InboundAdapter";

Parameter WITHDRAWN = "Withdrawn";

/// The item that reopens an issue in SCO.
Property IssueRecords As Ens.DataType.ConfigName [ InitialExpression = "Issue Records" ];

Parameter SETTINGS = "IssueRecords:Basic:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}";

Method OnProcessInput(pInput As %RegisteredObject, Output pOutput As %RegisteredObject) As %Status
{
    set sc = ##class(CrunchCo.Cubes).RefreshIfChanged()
    if $$$ISERR(sc) return sc
    set sc = ..LinkTasks()
    if $$$ISERR(sc) return sc
    set sc = ..WithdrawTasks()
    if $$$ISERR(sc) return sc
    return ..Reopen()
}

/// Bring running analyses up to date with their process: waiting for a person (the task is open), or finished.
Method LinkTasks() As %Status
{
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select a.ID as analysis, a.issueId as issue, (select max(t.ID) from EnsLib_Workflow.TaskResponse t where t.TaskStatus_SessionId = a.tSessionId and t.TaskStatus_Source = a.processName and t.TaskStatus_IsComplete = 0) as task, (select count(*) from Ens.MessageHeader h where h.SessionId = a.tSessionId and h.TargetConfigName = a.processName and h.Type = 1 and h.Status = 9) as handled, (select count(*) from Ens.BusinessProcess p where p.""%SessionId"" = a.tSessionId and p.""%ConfigName"" = a.processName and p.""%IsCompleted"" = 0) as running from SC_Core_Data_Internal.IssueAnalysis a where a.status = ? and a.tSessionId is not null and a.processName in (select Name from Ens_Config.Item where Production = ?)", "running custom bp", ##class(CrunchCo.Settings).#PRODUCTION)
    if rows.%SQLCODE < 0 return $$$ERROR($$$SQLCode, rows.%SQLCODE, rows.%Message)
    set sc = $$$OK
    while rows.%Next() && $$$ISOK(sc) {
        // IRIS removes a process that has finished
        if (rows.%Get("task") = "") && ('rows.%Get("handled") || rows.%Get("running")) continue
        set analysis = ##class(SC.Core.Data.Internal.IssueAnalysis).%OpenId(rows.%Get("analysis"), , .sc)
        if '$isobject(analysis) quit
        // sco-lint allow R07: SCO's own check misses this task, see the class comment
        set analysis.workflowId = rows.%Get("task"), analysis.status = $select(rows.%Get("task") = "": "completed", 1: "workflow")
        set sc = analysis.%Save()
        if $$$ISERR(sc) || (rows.%Get("task") = "") continue
        set issue = ##class(SC.Data.Issue).%OpenId(rows.%Get("issue"), , .sc)
        if '$isobject(issue) quit
        // sco-lint allow R07: as above
        set issue.status = "workflow", sc = issue.%Save()
    }
    return sc
}

/// Complete the open tasks of closed issues. The process that asked goes on and ends without doing anything.
Method WithdrawTasks() As %Status
{
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select a.ID as analysis, a.workflowId as task, i.uid from SC_Core_Data_Internal.IssueAnalysis a join SC_Data.Issue i on i.ID = a.issueId join EnsLib_Workflow.TaskResponse t on t.ID = a.workflowId where i.status = ? and t.TaskStatus_IsComplete = 0 and a.processName in (select Name from Ens_Config.Item where Production = ?)", "closed", ##class(CrunchCo.Settings).#PRODUCTION)
    if rows.%SQLCODE < 0 return $$$ERROR($$$SQLCode, rows.%SQLCODE, rows.%Message)
    set sc = $$$OK
    while rows.%Next() && $$$ISOK(sc) {
        set task = ##class(EnsLib.Workflow.TaskResponse).%OpenId(rows.%Get("task"), , .sc)
        if '$isobject(task) quit
        set sc = ##class(EnsLib.Workflow.Engine).CompleteTask(task, ..#WITHDRAWN)
        if $$$ISERR(sc) quit
        // finished here: SCO would finish it at its next run, and the issue could not be reopened before that
        set analysis = ##class(SC.Core.Data.Internal.IssueAnalysis).%OpenId(rows.%Get("analysis"), , .sc)
        if '$isobject(analysis) quit
        // sco-lint allow R07: as above
        set analysis.status = "completed", sc = analysis.%Save()
        $$$LOGINFO("Task "_rows.%Get("task")_" withdrawn: issue "_rows.%Get("uid")_" is closed")
    }
    return sc
}

/// Reopen the closed issues whose record meets the KPI and that nothing is pending for.
/// SCO finishes an answered analysis at its next run and closes the issue then, so an issue with one is left until after.
/// DISTINCT returns text in upper case unless %EXACT asks for it as stored; item names need it as stored.
Method Reopen() As %Status
{
    set kpis = ##class(%SQL.Statement).%ExecDirect(, "select distinct %EXACT(k.name) as name, %EXACT(k.analysisService) as analysisService from SC_Core_Analytics_KPI.KpiDefinition k join SC_Data.Issue i on %SQLUPPER(i.triggerObjectId) = %SQLUPPER(k.name) where i.status = ? and k.issueKpi = 1 and k.analysisService in (select Name from Ens_Config.Item where Production = ?)", "closed", ##class(CrunchCo.Settings).#PRODUCTION)
    if kpis.%SQLCODE < 0 return $$$ERROR($$$SQLCode, kpis.%SQLCODE, kpis.%Message)
    set sc = $$$OK
    while kpis.%Next() && $$$ISOK(sc) {
        kill meets
        set sc = ##class(CrunchCo.Cubes).Meets(kpis.%Get("name"), .meets)
        if $$$ISERR(sc) quit
        set issues = ##class(%SQL.Statement).%ExecDirect(, "select i.uid, i.impactedObjectId from SC_Data.Issue i where i.status = ? and %SQLUPPER(i.triggerObjectId) = %SQLUPPER(?) and not exists (select 1 from SC_Core_Data_Internal.IssueAnalysis a where a.issueId = i.ID and a.status in ('created', 'running custom bp', 'workflow'))", "closed", kpis.%Get("name"))
        while issues.%Next() {
            if '$data(meets(issues.%Get("impactedObjectId"))) continue
            if ##class(CrunchCo.Pending).Until(issues.%Get("uid")) '= "" continue
            set check = ##class(CrunchCo.Msg.IssueCheck).%New()
            set check.IssueUid = issues.%Get("uid"), check.ProcessName = kpis.%Get("analysisService")
            set sc = ..SendRequestSync(..IssueRecords, check)
            if $$$ISERR(sc) quit
        }
    }
    return sc
}

}
