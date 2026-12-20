Include (Ensemble, %sySecurity)

/// The installer of the CrunchCo solution. Every step can be run again and changes nothing the second time.
/// <p><method>Run</method> is the whole install on a new SCO Community Edition instance (the install command
/// calls it once the classes are loaded): system step, credentials, settings, the contest's dataset, our own dataset, the copy the reset restores
/// from, the cubes, the production, the workflow roles. The KPIs and the Scenario Analysis templates are then loaded
/// through SCO's REST APIs by the install command.</p>
/// <p>The production is the class <class>CrunchCo.Production</class>; nothing here builds a production item.</p>
Class CrunchCo.Setup
{

Parameter SIMULATOR = "/crunchco/sim";

/// The four screens, and below them, at /api, the solution's own calls.
Parameter SCREENS = "/crunchco";

/// The folder of our files, in the container. An install from the package keeps its own folder in ^CrunchCo.Folder.
Parameter FILES = "/opt/hr/src/";

/// A folder of ours, such as "web/".
ClassMethod Folder(name As %String = "") As %String
{
    return $get(^CrunchCo.Folder, ..#FILES)_name
}

/// The whole install. <var>datasetDir</var>: folder with the contest CSV files and bom.csv (see the install
/// command). <var>asOfDate</var>: the day the demonstration is counted for (YYYY-MM-DD), stored in the AsOfDate
/// setting when that is still blank. <var>user</var> and <var>password</var>: the account the solution calls SCO with;
/// the user also receives the roles' tasks.
ClassMethod Run(datasetDir As %String, asOfDate As %String = "", user As %String, password As %String) As %Status
{
    // errors are counted from here (the event log keeps UTC)
    set ^CrunchCo.Baseline = $zdatetime($ztimestamp, 3, 1, 3)
    set sc = ..Step("system", ..System())
    if $$$ISOK(sc) set sc = ..HoldMasterTask()
    if $$$ISOK(sc) set sc = ..Step("credentials", ..Credentials(user, password))
    if $$$ISOK(sc) set sc = ..Step("settings", ..Configure(asOfDate))
    if $$$ISOK(sc) set sc = ..Step("data", ..Data(datasetDir))
    if $$$ISOK(sc) set sc = ..Step("our own dataset", ##class(CrunchCoSim.Dataset).Load(..Folder("dataset/")))
    if $$$ISOK(sc) set sc = ..Step("SCO's cubes", ..SCOCubes())
    if $$$ISOK(sc) set sc = ..Step("copy for the reset", ##class(CrunchCo.Reset).Keep())
    if $$$ISOK(sc) set sc = ..Step("cubes", ##class(CrunchCo.Cubes).Build())
    if $$$ISOK(sc) set sc = ..Step("production", ..Production())
    if $$$ISOK(sc) set sc = ..Step("workflow roles", ..Roles(user))
    set resumed = ##class(%SYS.Task).Resume(##class(%SYS.Task).FindId("SC_MasterTask"))
    if $$$ISOK(sc) set sc = resumed
    write "setup: ", $select($$$ISOK(sc): "OK", 1: "FAILED"), !
    return sc
}

/// SCO's scheduled task builds the same cubes. It waits until the setup is done, or the two can hold each other's locks. A run that
/// has begun is given two minutes to end.
ClassMethod HoldMasterTask() As %Status [ Private ]
{
    set id = ##class(%SYS.Task).FindId("SC_MasterTask"), sc = ##class(%SYS.Task).Suspend(id, 1)
    if $$$ISERR(sc) return sc
    for try = 1:1:24 { quit:##class(%SYS.Task).%OpenId(id).RunningJobNumber=""  hang 5 }
    return $$$OK
}

/// Print one step's result.
ClassMethod Step(name As %String, sc As %Status) As %Status [ Private ]
{
    write "setup step ", name, ": ", $select($$$ISOK(sc): "ok", 1: $system.Status.GetErrorText(sc)), !
    return sc
}

/// System configuration (%SYS): the image ships with expired passwords, and the simulated outside systems need a web
/// application.
ClassMethod System() As %Status
{
    set ns = $namespace, files = ..Folder("web/")
    new $namespace
    set $namespace = "%SYS"
    set sc = ##class(Security.Users).UnExpireUserPasswords("*")
    if $$$ISERR(sc) return sc
    set sc = ..WebApplication(..#SIMULATOR, ns, "CrunchCoSim.REST", "CrunchCo test environment: the simulated outside systems")
    if $$$ISERR(sc) return sc
    set sc = ..WebApplication(..#SCREENS_"/api", ns, "CrunchCo.REST", "CrunchCo: the solution's own calls")
    if $$$ISERR(sc) return sc
    return ..WebApplication(..#SCREENS, ns, "", "CrunchCo: the screens", files)
}

/// A web application: a REST class, which asks for a sign-in, or with no class the files in <var>files</var>.
/// The files hold no data and are open to all; everything they show comes from the calls. One that exists is brought up to
/// date. Runs in %SYS.
ClassMethod WebApplication(path As %String, namespace As %String, class As %String, description As %String, files As %String = "") As %Status [ Private ]
{
    set props("NameSpace") = namespace, props("DispatchClass") = class, props("Description") = description
    set props("AutheEnabled") = $select(class = "": $$$AutheUnauthenticated, 1: $$$AutheCache)
    if class = "" set props("Path") = files, props("ServeFiles") = 1, props("ServeFilesTimeout") = 60
    if ##class(Security.Applications).Exists(path) return ##class(Security.Applications).Modify(path, .props)
    return ##class(Security.Applications).Create(path, .props)
}

/// The accounts the solution signs in with, kept as Interoperability credentials: SCO's own REST APIs, and the
/// outside systems (in the test environment the same account). A credential that exists is kept.
ClassMethod Credentials(user As %String, password As %String) As %Status
{
    set sc = $$$OK
    for name = "SCO API", "Outside systems" {
        if ##class(Ens.Config.Credentials).%ExistsId(name) continue
        set sc = ##class(Ens.Config.Credentials).SetCredential(name, user, password, 1)
        if $$$ISERR(sc) quit
    }
    return sc
}

/// The settings and lookup tables (<class>CrunchCo.Settings</class>), and the as-of date when it is still blank.
ClassMethod Configure(asOfDate As %String = "") As %Status
{
    set sc = ##class(CrunchCo.Settings).Install()
    if $$$ISERR(sc) return sc
    if '##class(Ens.Config.DefaultSettings).%ExistsId(##class(CrunchCo.Settings).#PRODUCTION_"||Weather Service||*||HTTPServer") set sc = ..WeatherServer("weather")
    if $$$ISERR(sc) return sc
    if (asOfDate '= "") && (##class(CrunchCo.Settings).Get("AsOfDate") = "") {
        if $zdateh(asOfDate, 3, , , , , , , "") = "" return $$$ERROR($$$GeneralError, "Not a date (YYYY-MM-DD): "_asOfDate)
        set sc = ##class(CrunchCo.Settings).Set("AsOfDate", asOfDate)
    }
    return sc
}

/// The address of the weather service, kept in System Default Settings because it depends on where this is installed.
ClassMethod WeatherServer(server As %String) As %Status
{
    set key = ##class(CrunchCo.Settings).#PRODUCTION_"||Weather Service||*||HTTPServer", row = ##class(Ens.Config.DefaultSettings).%OpenId(key)
    if '$isobject(row) {
        set row = ##class(Ens.Config.DefaultSettings).%New(), row.ProductionName = ##class(CrunchCo.Settings).#PRODUCTION
        set row.ItemName = "Weather Service", row.HostClassName = "*", row.SettingName = "HTTPServer", row.Description = "The host of the weather service."
    }
    set row.SettingValue = server
    return row.%Save()
}

/// Load the contest dataset with SCO's loader when the data model is empty, then build SCO's cubes.
ClassMethod Data(datasetDir As %String) As %Status
{
    &sql(select count(*) into :n from SC_Data.Product)
    if SQLCODE < 0 return $$$ERROR($$$SQLCode, SQLCODE, %msg)
    // data that was there before this installer is never touched; only a load of its own that was stopped part way is begun again
    if n && '$data(^CrunchCo.Loading) return $$$OK
    set sc = $$$OK
    if n set sc = ##class(SC.Core.Util.DataLoader).DeleteAll()
    if $$$ISERR(sc) return sc
    set ^CrunchCo.Loading = 1
    set sc = ##class(SC.Core.Util.DataLoader).LoadData(datasetDir)
    if $$$ISOK(sc) set sc = ##class(SC.Core.Util.DataLoader).LoadBOM(datasetDir)
    if $$$ISOK(sc) kill ^CrunchCo.Loading
    return sc
}

/// Build SCO's own cubes, once. SCO's scheduled task may be building one of them at the same moment and hold its lock, so a
/// build that fails is tried again for up to three minutes.
ClassMethod SCOCubes() As %Status
{
    if $get(^CrunchCo.SCOCubes) return $$$OK
    for try = 1:1:18 {
        set sc = ##class(SC.Core.Tasks.BuildCubes).%New().OnTask()
        if $$$ISOK(sc) set ^CrunchCo.SCOCubes = 1 quit
        write "setup: SCO's cubes are not built yet, trying again: ", $system.Status.GetErrorText(sc), !
        hang 10
    }
    return sc
}

/// Make <class>CrunchCo.Production</class> the running production and the one started with the instance.
ClassMethod Production() As %Status
{
    set name = ##class(CrunchCo.Settings).%GetParameter("PRODUCTION")
    set sc = ..Folders(name)
    if $$$ISERR(sc) return sc
    set sc = ##class(Ens.Director).GetProductionStatus(.running, .state)
    if $$$ISERR(sc) return sc
    if (state = $$$eProductionStateRunning) && (running = name) {
        set sc = ##class(Ens.Director).UpdateProduction()
    } else {
        if state = $$$eProductionStateRunning set sc = ##class(Ens.Director).StopProduction(60)
        if $$$ISOK(sc) set sc = ##class(Ens.Director).StartProduction(name)
    }
    if $$$ISOK(sc) set sc = ##class(Ens.Director).SetAutoStart(name)
    return sc
}

/// Create the folders named by the file adapters of the production.
ClassMethod Folders(production As %String) As %Status
{
    set definition = ##class(Ens.Config.Production).%OpenId(production, , .sc)
    if '$isobject(definition) return sc
    for i = 1:1:definition.Items.Count() {
        set settings = definition.Items.GetAt(i).Settings
        for j = 1:1:settings.Count() {
            set setting = settings.GetAt(j)
            if '$listfind($listbuild("FilePath", "ArchivePath", "ReplyPath"), setting.Name) || (setting.Value = "") continue
            if '##class(%File).DirectoryExists(setting.Value) && '##class(%File).CreateDirectoryChain(setting.Value) return $$$ERROR($$$GeneralError, "Cannot create the folder "_setting.Value)
        }
    }
    return $$$OK
}

/// A workflow role for every task queue in the production (the items of class EnsLib.Workflow.Operation), and
/// <var>workflowUser</var> (default: the user running the installer) as a member of each, so no task is left
/// without somebody to take it.
ClassMethod Roles(workflowUser As %String = "") As %Status
{
    if workflowUser = "" set workflowUser = $username
    set sc = $$$OK
    if '##class(EnsLib.Workflow.UserDefinition).%ExistsId(workflowUser) set sc = ##class(EnsLib.Workflow.UserDefinition).CreateUser(workflowUser)
    set rs = ##class(%SQL.Statement).%ExecDirect(, "select Name from Ens_Config.Item where Production = ? and ClassName = ?", ##class(CrunchCo.Settings).%GetParameter("PRODUCTION"), "EnsLib.Workflow.Operation")
    if rs.%SQLCODE < 0 return $$$ERROR($$$SQLCode, rs.%SQLCODE, rs.%Message)
    while rs.%Next() && $$$ISOK(sc) {
        set role = rs.%Get("Name")
        if '##class(EnsLib.Workflow.RoleDefinition).%ExistsId(role) set sc = ##class(EnsLib.Workflow.RoleDefinition).CreateRole(role)
        if $$$ISOK(sc) && '##class(EnsLib.Workflow.RoleMembership).%ExistsId(role_"||"_workflowUser) set sc = ##class(EnsLib.Workflow.RoleDefinition).AddUserToRole(role, workflowUser)
    }
    return sc
}

/// SC_MasterTask's last run as "finished|error".
ClassMethod MasterTaskState() As %String
{
    set task = ##class(%SYS.Task).%OpenId(##class(%SYS.Task).FindId("SC_MasterTask"))
    return $select($isobject(task): $zdatetime(task.LastFinished, 3)_"|"_task.Error, 1: "|not found")
}

/// Print the state an install is checked by: SC_MasterTask's last run, the running production, the issues by
/// KPI and status, the analyses by status, and the errors in the production's event log.
ClassMethod Status()
{
    write "SC_MasterTask (last finished|error): ", ##class(CrunchCo.Setup).MasterTaskState(), !
    set sc = ##class(Ens.Director).GetProductionStatus(.running, .state)
    write "production: ", $get(running), " state ", $get(state), " (1 = running)", !
    write "as-of date: ", ##class(CrunchCo.Clock).Date(), !
    set rs = ##class(%SQL.Statement).%ExecDirect(, "select triggerObjectId, status, count(*) as n from SC_Data.Issue group by triggerObjectId, status order by 1, 2")
    set total = 0
    while rs.%Next() {
        write "issues ", rs.%Get("triggerObjectId"), " ", rs.%Get("status"), " ", rs.%Get("n"), !
        if rs.%Get("status") '= "closed" set total = total + rs.%Get("n")
    }
    write "issues not closed: ", total, !
    set rs = ##class(%SQL.Statement).%ExecDirect(, "select status, count(*) as n from SC_Core_Data_Internal.IssueAnalysis group by status order by 1")
    set busy = 0
    while rs.%Next() {
        write "analyses ", rs.%Get("status"), " ", rs.%Get("n"), !
        if '$listfind($listbuild("completed", "workflow", "failed", "terminated"), rs.%Get("status")) set busy = busy + rs.%Get("n")
    }
    write "analyses in progress: ", busy, !
    // SCO fails the analysis of an issue that closed before the analysis ran; only the others need a look
    set rs = ##class(%SQL.Statement).%ExecDirect(, "select count(*) as n from SC_Core_Data_Internal.IssueAnalysis a join SC_Data.Issue i on i.ID = a.issueId where a.status = ? and i.status <> ?", "failed", "closed")
    if rs.%Next() write "open issues with a failed analysis: ", rs.%Get("n"), !
    // a system that did not answer, or a step that failed, is tried again after some minutes
    set rs = ##class(%SQL.Statement).%ExecDirect(, "select count(*) as n from SC_Core_Data_Internal.IssueAnalysis a join SC_Data.Issue i on i.ID = a.issueId where i.status <> 'closed' and a.ID = (select max(b.ID) from SC_Core_Data_Internal.IssueAnalysis b where b.issueId = i.ID) and (a.supportingData like '%""outcome"":""notChecked""%' or a.supportingData like '%""outcome"":""failed""%')")
    if rs.%Next() write "open issues waiting for another try: ", rs.%Get("n"), !
    // SCO's own item logs an error for each analysis of an issue that closed in the meantime; it has no effect
    set rs = ##class(%SQL.Statement).%ExecDirect(, "select count(*) as n from Ens_Util.Log where Type = 2 and ConfigName <> ? and TimeLogged > ?", "Run Issue Analysis", $get(^CrunchCo.Baseline, 0))
    if rs.%Next() write "production errors since install: ", rs.%Get("n"), !
    set rs = ##class(%SQL.Statement).%ExecDirect(, "select top 5 TimeLogged, ConfigName, %EXACT(Text) as text from Ens_Util.Log where Type = 2 and ConfigName <> ? and TimeLogged > ? order by ID desc", "Run Issue Analysis", $get(^CrunchCo.Baseline, 0))
    while rs.%Next() { write "error ", rs.%Get("TimeLogged"), " ", rs.%Get("ConfigName"), ": ", $translate($extract(rs.%Get("text"), 1, 300), $char(13, 10), "  "), ! }
}

}
