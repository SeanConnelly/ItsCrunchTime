Include %occStatus

/// What an issue is waiting for. A date is pending while a <class>CrunchCo.Process.RecheckLater</class> holds it.
Class CrunchCo.Pending
{

/// The day an issue is waiting for (YYYY-MM-DD) and the reason, or "" when nothing is pending.
ClassMethod Until(issueUid As %String, Output reason As %String) As %String [ SqlProc ]
{
    set (until, reason) = ""
    // a wait of some minutes has no day
    &sql(select top 1 c.until, c.reason into :until, :reason
         from CrunchCo_Process.RecheckLater p join CrunchCo_Process_RecheckLater.Context c on c.ID = p."%Context"
         where c.issueUid = :issueUid and c.until is not null and p."%IsCompleted" = 0 order by c.until desc)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    if 'SQLCODE return until
    &sql(select top 1 c.until, c.reason into :until, :reason
         from CrunchCo_Process.AwaitSupplierReply p join CrunchCo_Process_AwaitSupplierReply.Context c on c.ID = p."%Context"
         where c.issueUid = :issueUid and p."%IsCompleted" = 0 order by c.until desc)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    return until
}

}
