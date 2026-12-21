Include %occStatus

/// The IRIS init method of the online demo on InterSystems Developer Cloud (the Dockerfile in the root):
/// <code>SC:##class(CrunchCoDemo.Init).Run()</code>. Not part of an install with install.sh or IPM.
/// <p>Developer Cloud runs the init method as a start hook, which must end quickly. So <method>Run</method> sets the
/// administrator password and starts <method>Install</method> as a background job, which does the rest. The job
/// writes its result to the IRIS log (messages.log), where the Developer Cloud portal shows it. Every step can be
/// repeated, so the same happens at every start of the container.</p>
Class CrunchCoDemo.Init
{

/// The demo account. The password is the same, and is filled in on the sign-in form.
Parameter USER = "sam";

/// Where the Dockerfile put the code.
Parameter FOLDER = "/opt/hr/src/";

/// The accounts that get the administrator password.
Parameter ADMINS = "superuser,_SYSTEM,Admin";

/// Tries of the install, a minute apart: just after a start IRIS's Task Manager can hold the lock the install needs.
Parameter TRIES = 5;

/// The init method: quick, every start.
ClassMethod Run() As %Status
{
    set password = $system.Util.GetEnviron("CRUNCH_ADMIN_PASSWORD")
    if password = "" set password = "SYS"
    set sc = ..AdminPassword(password)
    if $$$ISOK(sc) job ##class(CrunchCoDemo.Init).Install(password)
    if $$$ISERR(sc) { do $system.Status.DisplayError(sc) } else { write !, "CRUNCH-DEMO-OK: the install goes on in the background", ! }
    return sc
}

/// The install, as the IPM package does it (<class>CrunchCo.Package</class>), then what the demo adds. It also starts
/// the weather service, a Python program beside IRIS. SCO raises the issues in the minutes after.
ClassMethod Install(password As %String)
{
    do ..Log("install started")
    for try = 1:1:..#TRIES {
        set sc = ##class(CrunchCo.Package).Install(..#FOLDER, "superuser", password)
        quit:$$$ISOK(sc)
        do ..Log("install try "_try_" failed: "_$system.Status.GetErrorText(sc))
        hang 60
    }
    if $$$ISOK(sc) set sc = ..Credentials(password)
    if $$$ISOK(sc) set sc = ..DemoUser()
    if $$$ISOK(sc) set sc = ##class(CrunchCoDemo.Reset).Schedule()
    do ..Log($select($$$ISOK(sc): "install OK", 1: "install FAILED: "_$system.Status.GetErrorText(sc)), $select($$$ISOK(sc): 0, 1: 2))
}

ClassMethod Log(text As %String, severity As %Integer = 0) [ Private ]
{
    do ##class(%SYS.System).WriteToConsoleLog("[Crunch Time demo] "_text, , severity)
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
