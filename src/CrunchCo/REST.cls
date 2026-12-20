Include (%occStatus, Ensemble)

/// The solution's own calls, for what SCO's REST APIs do not offer.
/// <ul>
/// <li>GET /nextlot/{component}: the lot to pick next (<class>CrunchCo.NextLot</class>). 404 for an unknown component;
/// 200 with a reason when no lot qualifies.</li>
/// <li>GET /frame, /dashboard, /tasks, /cover/{component}, /reports, /settings: what the screens show.</li>
/// <li>PUT /settings: save changed settings.</li>
/// <li>POST /decisions: [{issue, comment, selectedOption}]. The same as SCO's completeissueworkflow, and done by it, for
/// somebody who has the role each issue was given to.</li>
/// <li>POST /putaside, /headoffice, /reports/send: through the production item Screens.</li>
/// <li>POST /signout: end the session.</li>
/// <li>POST /humidity: a reading of the dock sensor, through the production item Humidity Sensor.</li>
/// </ul>
Class CrunchCo.REST Extends %CSP.REST
{

Parameter CONTENTTYPE = "application/json";

Parameter CHARSET = "utf-8";

Parameter UseSession = 1;

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
<Route Url="/nextlot/:component" Method="GET" Call="NextLot"/>
<Route Url="/frame" Method="GET" Call="Frame"/>
<Route Url="/dashboard" Method="GET" Call="Dashboard"/>
<Route Url="/tasks" Method="GET" Call="Tasks"/>
<Route Url="/cover/:component" Method="GET" Call="Cover"/>
<Route Url="/baskets" Method="GET" Call="Baskets"/>
<Route Url="/reports" Method="GET" Call="Reports"/>
<Route Url="/reports/send" Method="POST" Call="SendShortDated"/>
<Route Url="/settings" Method="GET" Call="Settings"/>
<Route Url="/settings" Method="PUT" Call="SaveSettings"/>
<Route Url="/decisions" Method="POST" Call="Decisions"/>
<Route Url="/putaside" Method="POST" Call="PutAside"/>
<Route Url="/headoffice" Method="POST" Call="HeadOffice"/>
<Route Url="/humidity" Method="POST" Call="Humidity"/>
<Route Url="/signout" Method="POST" Call="SignOut"/>
</Routes>
}

ClassMethod NextLot(component As %String) As %Status
{
    set answer = ##class(CrunchCo.NextLot).For(component)
    if '$isobject(answer) return ..Refuse(..#HTTP404NOTFOUND, "No such component")
    return ..Give(answer)
}

/// Who is signed in, and the day the figures are for.
ClassMethod Frame() As %Status
{
    return ..Give(##class(CrunchCo.Screens.Tasks).Frame())
}

ClassMethod Dashboard() As %Status
{
    return ..Give(##class(CrunchCo.Screens.Dashboard).Read())
}

ClassMethod Tasks() As %Status
{
    return ..Give(##class(CrunchCo.Screens.Tasks).Read())
}

ClassMethod Cover(component As %String) As %Status
{
    set answer = ##class(CrunchCo.Screens.Cover).Read(component)
    if '$isobject(answer) return ..Refuse(..#HTTP404NOTFOUND, "No such component")
    return ..Give(answer)
}

ClassMethod Baskets() As %Status
{
    return ..Give(##class(CrunchCo.Screens.Baskets).Read())
}

ClassMethod Reports() As %Status
{
    set answer = ##class(CrunchCo.Reports).ShortDated(), answer.season = ##class(CrunchCo.Reports).Season(), answer.sentOn = ##class(CrunchCo.Settings).Get("ReportDay")
    set answer.recipient = "head office", answer.frame = ##class(CrunchCo.Screens.Tasks).Frame()
    return ..Give(answer)
}

ClassMethod SendShortDated() As %Status
{
    return ..Ask("Screens", ##class(CrunchCo.Reports).ShortDatedMail())
}

ClassMethod Settings() As %Status
{
    set answer = ##class(CrunchCo.Screens.Settings).Read()
    return ..Give(answer)
}

ClassMethod SaveSettings() As %Status
{
    set sc = ##class(CrunchCo.Screens.Settings).Save(##class(%DynamicArray).%FromJSON(%request.Content))
    if $$$ISERR(sc) return ..Refuse("400 Bad Request", $system.Status.GetErrorText(sc))
    return ..Settings()
}

/// One decision can be about many issues, such as every expired lot. SCO takes some seconds for each, so they are completed
/// side by side by worker jobs, which finish also when the person leaves the page. The session is not held meanwhile.
ClassMethod Decisions() As %Status
{
    set decisions = ##class(%DynamicArray).%FromJSON(%request.Content), each = decisions.%GetIterator(), queue = $system.WorkMgr.%New("", 4), asked = 0
    if '$isobject(queue) return %objlasterror
    while each.%GetNext(, .decision) {
        set role = ##class(CrunchCo.Screens.Tasks).RoleAsked(decision.issue)
        if role = "" continue
        if '##class(CrunchCo.Screens.Tasks).HasRole(role) return ..Refuse("403 Forbidden", "Only the role "_role_" can decide this")
        set asked = asked + 1, asked(asked) = decision
    }
    if 'asked return ..Refuse("409 Conflict", "This has been decided already, or is no longer open")
    do %session.Unlock()
    for n = 1:1:asked {
        set sc = queue.Queue("##class(CrunchCo.REST).Complete", asked(n).issue, asked(n).selectedOption, asked(n).comment)
        if $$$ISERR(sc) return sc
    }
    set sc = queue.WaitForComplete()
    if $$$ISERR(sc) return ..Refuse("409 Conflict", $system.Status.GetOneErrorText(sc))
    return ..Give({"accepted":(asked)})
}

/// Complete the workflow of one issue through SCO.
ClassMethod Complete(issue As %String, option As %String, comment As %String) As %Status
{
    set answer = ##class(SC.Core.API.KPI.IssueApiImpl).CompleteWorkflow(issue, {"selectedOption":(option), "comment":(comment)}, .status)
    return $select($get(status, 200) < 300: $$$OK, $isobject(answer): $$$ERROR($$$GeneralError, answer.%ToJSON()), 1: $$$ERROR($$$GeneralError, "SCO did not take the decision"))
}

ClassMethod PutAside() As %Status
{
    set request = ##class(CrunchCo.Msg.PutAside).%New(), sc = request.%JSONImport(%request.Content)
    if $$$ISERR(sc) return ..Refuse("400 Bad Request", $system.Status.GetErrorText(sc))
    if $zdateh(request.Until, 3, , , , , , , "") <= ##class(CrunchCo.Clock).Today() return ..Refuse("400 Bad Request", "The day has to be after today")
    set role = ##class(CrunchCo.Screens.Tasks).RoleAsked(request.IssueUid)
    if role = "" return ..Refuse("409 Conflict", "This has been decided already, or is no longer open")
    if '##class(CrunchCo.Screens.Tasks).HasRole(role) return ..Refuse("403 Forbidden", "Only the role "_role_" can decide this")
    set request.DecidedBy = $username
    return ..Ask("Screens", request)
}

ClassMethod HeadOffice() As %Status
{
    if '##class(CrunchCo.Screens.Tasks).HasRole(##class(CrunchCo.Screens.Settings).#ROLE) return ..Refuse("403 Forbidden", "Only the warehouse manager can record this decision")
    set request = ##class(CrunchCo.Msg.HeadOfficeDecision).%New(), sc = request.%JSONImport(%request.Content)
    if $$$ISERR(sc) return ..Refuse("400 Bad Request", $system.Status.GetErrorText(sc))
    if '$listfind($listbuild("Discount", "Donate", "WriteOff"), request.Decision) return ..Refuse("400 Bad Request", "The decision is Discount, Donate or WriteOff")
    set request.DecidedBy = $username, request.DecidedAt = ##class(CrunchCo.Clock).Now()
    return ..Ask("Screens", request)
}

ClassMethod Humidity() As %Status
{
    set request = ##class(CrunchCo.Msg.HumidityCheck).%New(), sc = request.%JSONImport(%request.Content)
    if $$$ISERR(sc) return ..Refuse("400 Bad Request", $system.Status.GetErrorText(sc))
    return ..Ask("Humidity Sensor", request)
}

ClassMethod SignOut() As %Status
{
    set %session.EndSession = 1
    return ..Give({"signedOut":true})
}

/// Hand a request to a service of the production.
ClassMethod Ask(item As %String, request As Ens.Request) As %Status [ Private ]
{
    set sc = ##class(Ens.Director).CreateBusinessService(item, .service)
    if $$$ISOK(sc) set sc = service.ProcessInput(request)
    if $$$ISERR(sc) return ..Refuse("503 Service Unavailable", $system.Status.GetErrorText(sc))
    return ..Give({"accepted":true})
}

ClassMethod Give(answer As %DynamicAbstractObject) As %Status [ Private ]
{
    do %response.SetHeader("Cache-Control", "no-store")
    write answer.%ToJSON()
    return $$$OK
}

ClassMethod Refuse(status As %String, reason As %String) As %Status [ Private ]
{
    set %response.Status = status
    return ..Give({"reason":(reason)})
}

}
