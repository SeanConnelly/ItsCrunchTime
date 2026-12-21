Include %occStatus

/// The IRIS init method of the online demo on InterSystems Developer Cloud (the Dockerfile in the root):
/// <code>SC:##class(CrunchCoDemo.Init).Run()</code>. Not part of an install with install.sh or IPM.
/// <p>The install is done when the image is built (<method>Build</method>), because Developer Cloud runs the init
/// method as a start hook with a short time limit. <method>Run</method>, at every start of the container, only sets
/// the administrator password, creates the demo account, schedules the reset and starts the weather service. Every
/// step can be repeated.</p>
Class CrunchCoDemo.Init
{

/// The demo account. The password is the same, and is filled in on the sign-in form.
Parameter USER = "sam";

/// Where the Dockerfile put the code.
Parameter FOLDER = "/opt/hr/src/";

/// The accounts that get the administrator password.
Parameter ADMINS = "superuser,_SYSTEM,Admin";

/// Minutes the build waits for SCO to raise and analyse the issues.
Parameter WAIT = 20;

/// The init method: quick, every start.
ClassMethod Run() As %Status
{
    set password = $system.Util.GetEnviron("CRUNCH_ADMIN_PASSWORD")
    if password = "" set password = "SYS"
    set sc = ..AdminPassword(password)
    if $$$ISOK(sc) set sc = ..Credentials(password)
    if $$$ISOK(sc) set sc = ..DemoUser()
    if $$$ISOK(sc) set sc = ##class(CrunchCoDemo.Reset).Schedule()
    // the weather service is a Python program beside IRIS; a job of its own, so it outlives the start hook
    if $$$ISOK(sc) job ##class(CrunchCo.Package).Weather()
    if $$$ISERR(sc) { do $system.Status.DisplayError(sc) } else { write !, "CRUNCH-DEMO-OK", ! }
    return sc
}

/// The install, while the image is built: as the IPM package does it (<class>CrunchCo.Package</class>), with the
/// image's own password, then a wait until SCO has raised and analysed the issues, so the demo is ready at its start.
ClassMethod Build() As %Status
{
    set sc = ##class(CrunchCo.Package).Install(..#FOLDER, "superuser", "SYS")
    if $$$ISERR(sc) return sc
    for minute = 1:1:..#WAIT * 2 {
        if ..Ready() write !, "build: SCO has raised and analysed the issues", ! return $$$OK
        hang 30
    }
    return $$$ERROR($$$GeneralError, "SCO did not raise and analyse the issues in "_..#WAIT_" minutes")
}

/// The issues are raised and analysed, and the late shipments have been checked with the carriers.
ClassMethod Ready() As %Boolean
{
    set issues = ..Count("select count(*) as n from SC_Data.Issue")
    set busy = ..Count("select count(*) as n from SC_Core_Data_Internal.IssueAnalysis where status not in ('completed', 'workflow', 'failed', 'terminated')")
    set checked = ..Count("select count(*) as n from SC_Data.Issue where triggerObjectId in ('CCInboundLate', 'CCStoreDeliveryOverdue')")
    return issues && 'busy && (checked = 52)
}

ClassMethod Count(sql As %String) As %Integer [ Private ]
{
    set rs = ##class(%SQL.Statement).%ExecDirect(, sql)
    return $select(rs.%Next(): +rs.%Get("n"), 1: 0)
}

/// The image's administrator accounts all have the published password SYS.
ClassMethod AdminPassword(password As %String) As %Status
{
    new $namespace
    set $namespace = "%SYS", sc = $$$OK
    for i = 1:1:$length(..#ADMINS, ",") {
        set name = $piece(..#ADMINS, ",", i)
        if '##class(Security.Users).Exists(name) continue
        kill props
        set props("Password") = password, props("ChangePassword") = 0, props("PasswordNeverExpires") = 1
        set sc = ##class(Security.Users).Modify(name, .props)
        if $$$ISERR(sc) quit
    }
    return sc
}

/// The production calls SCO's REST APIs with the administrator account: keep its stored password in step.
ClassMethod Credentials(password As %String) As %Status
{
    set rs = ##class(%SQL.Statement).%ExecDirect(, "select ID from Ens_Config.Credentials where Username = ?", "superuser"), sc = $$$OK
    while rs.%Next() && $$$ISOK(sc) { set sc = ##class(Ens.Config.Credentials).SetCredential(rs.%Get("ID"), "superuser", password, 1) }
    return sc
}

/// The account a visitor signs in with. It has no roles of its own, so it cannot use the Management Portal. The
/// web application of the screens' calls grants what those calls need, only while they run.
ClassMethod DemoUser() As %Status
{
    set app = ##class(CrunchCo.Setup).#SCREENS_"/api"
    new $namespace
    set $namespace = "%SYS"
    if '##class(Security.Users).Exists(..#USER) {
        set sc = ##class(Security.Users).Create(..#USER, "", ..#USER, "Sam, warehouse manager (demo account)", "SC", , , 0, 1)
    } else {
        set props("Password") = ..#USER, props("Roles") = "", props("ChangePassword") = 0, props("Enabled") = 1
        set sc = ##class(Security.Users).Modify(..#USER, .props)
    }
    if $$$ISERR(sc) return sc
    kill props
    set sc = ##class(Security.Applications).Get(app, .props)
    if $$$ISERR(sc) return sc
    set props("MatchRoles") = ":%All"
    set sc = ##class(Security.Applications).Modify(app, .props)
    if $$$ISERR(sc) return sc
    set $namespace = "SC"
    // the workflow roles, so that Sam is asked the same questions as the administrator
    return ##class(CrunchCo.Setup).Roles(..#USER)
}

}
