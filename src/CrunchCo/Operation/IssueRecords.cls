/// Issues in SCO, through SCO's own REST APIs: reopen one and have it analysed again. SCO raises an issue once for a
/// record and KPI, so a problem that comes back has to reopen the issue it had.
Class CrunchCo.Operation.IssueRecords Extends CrunchCo.Operation.Http
{

/// This item does one thing at a time, and a person putting an issue aside waits for it. So it never waits for an
/// analysis itself: an issue SCO has queued is analysed with the records as they are then, which is what was asked
/// for, and for one whose analysis is running the answer is Busy.
Method CheckAgain(request As CrunchCo.Msg.IssueCheck, Output response As CrunchCo.Msg.IssueChecked) As %Status
{
    set response = ##class(CrunchCo.Msg.IssueChecked).%New()
    set uid = $zconvert(request.IssueUid, "O", "URL")
    &sql(select status into :status from SC_Data.Issue where uid = :request.IssueUid)
    if SQLCODE return $$$ERROR($$$GeneralError, "No issue "_request.IssueUid_" in SCO")
    &sql(select count(*), sum(case a.status when 'created' then 1 else 0 end) into :active, :queued from SC_Core_Data_Internal.IssueAnalysis a join SC_Data.Issue i on i.ID = a.issueId where i.uid = :request.IssueUid and a.status in ('created', 'running custom bp'))
    if SQLCODE < 0 return $$$ERROR($$$SQLCode, SQLCODE, %msg)
    if active set response.Busy = 'queued return $$$OK
    // a process that is carrying out an answer: SCO has closed the issue already, and asking again would lose the answer
    &sql(select count(*) into :answered from SC_Core_Data_Internal.IssueAnalysis a join SC_Data.Issue i on i.ID = a.issueId join Ens.BusinessProcess p on p."%SessionId" = a.tSessionId and p."%ConfigName" = a.processName
         where i.uid = :request.IssueUid and p."%IsCompleted" = 0 and not exists (select 1 from EnsLib_Workflow.TaskResponse t where t.TaskStatus_SessionId = a.tSessionId and t.TaskStatus_Source = a.processName and t.TaskStatus_IsComplete = 0))
    if SQLCODE < 0 return $$$ERROR($$$SQLCode, SQLCODE, %msg)
    if answered set response.Busy = 1 return $$$OK
    if status = "closed" {
        set open = ##class(CrunchCo.Msg.IssueState).%New(), open.status = "open"
        set sc = ..Send("PATCH", "/scdata/v1/issues/"_uid, open)
        if $$$ISERR(sc) return sc
    }
    set run = ##class(CrunchCo.Msg.IssueState).%New(), run.processName = request.ProcessName
    return ..Send("POST", "/scbi/v1/runissueanalysis/"_uid, run)
}

/// Close the issue for now, and keep until when and why. Issue Upkeep withdraws the task of a closed issue, and reopens
/// the issue once the day kept by Recheck Later has come.
/// <p>Not with SCO's WorkflowActionStatus: that waits 25 seconds for an answer nobody has given.</p>
Method PutAside(request As CrunchCo.Msg.PutAside, Output response As Ens.Response) As %Status
{
    &sql(select top 1 a.ID into :id from SC_Core_Data_Internal.IssueAnalysis a join SC_Data.Issue i on i.ID = a.issueId where i.uid = :request.IssueUid and i.status = 'workflow' order by a.runSequence desc, a.ID desc)
    if SQLCODE return $$$ERROR($$$GeneralError, "Nobody is asked about the issue "_request.IssueUid)
    set finding = {"outcome":"review", "answer":("Put aside until "_##class(CrunchCo.Facts).Day(request.Until)_"."_$select(request.Reason = "": "", 1: " "_request.Reason)), "until":(request.Until), "checked":[($extract(##class(CrunchCo.Clock).Now(), 12, 16)_" Put aside by "_request.DecidedBy)]}.%ToJSON()
    &sql(update SC_Core_Data_Internal.IssueAnalysis set supportingData = :finding where ID = :id)
    if SQLCODE < 0 return $$$ERROR($$$SQLCode, SQLCODE, %msg)
    set closed = ##class(CrunchCo.Msg.IssueState).%New(), closed.status = "closed"
    return ..Send("PATCH", "/scdata/v1/issues/"_$zconvert(request.IssueUid, "O", "URL"), closed)
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="CrunchCo.Msg.IssueCheck"><Method>CheckAgain</Method></MapItem>
  <MapItem MessageType="CrunchCo.Msg.PutAside"><Method>PutAside</Method></MapItem>
</MapItems>
}

}
