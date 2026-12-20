Include (%occStatus, %occErrors)

/// The install from the IPM package (module.xml). IPM loads and compiles the classes; <method>Install</method> does the rest of what
/// install.sh does. It does not wait for SCO to raise the issues: <method>Check</method> tells how far that is.
Class CrunchCo.Package
{

/// Where the contest's dataset is kept, as in install.sh.
Parameter DATASET = "/external/dataset/";

Parameter ASOFDATE = "2026-12-11";

/// <var>folder</var>: where IPM copied the files that are not classes. <var>user</var> and <var>password</var>: the account for SCO's REST APIs.
ClassMethod Install(folder As %String, user As %String, password As %String) As %Status
{
    if '##class(%Dictionary.CompiledClass).%ExistsId("SC.Core.Util.DataLoader") return $$$ERROR($$$GeneralError, "Install this package in the namespace SC of Supply Chain Orchestrator.")
    set ^CrunchCo.Folder = ##class(%File).NormalizeDirectory(folder)
    set installer = ##class(CrunchCo.Setup).Folder("installer/")
    set sc = ..Command("bash", installer_"fetch-dataset.sh", ..#DATASET)
    if $$$ISOK(sc) set sc = ..Weather()
    // SCO's own production is running, and does not stop unless it is told to
    if $$$ISOK(sc) && ##class(Ens.Director).IsProductionRunning() set sc = ##class(Ens.Director).StopProduction(30, 1)
    if $$$ISOK(sc) set sc = ##class(CrunchCo.Setup).Run(..#DATASET, ..#ASOFDATE, user, password)
    if $$$ISOK(sc) set sc = ..Command("env", "SCO_USER="_user, "SCO_PASSWORD="_password, "python3", "-I", installer_"load-definitions.py", ##class(CrunchCo.Setup).Folder())
    if $$$ISOK(sc) write !, "Crunch Time SCO is installed. SCO raises the issues in the next minutes. To see how far it is:", !, "  do ##class(CrunchCo.Package).Check()", !
    return sc
}

/// The simulated weather service. install.sh runs it in a container of its own, with the host name "weather". A package cannot
/// start a container, so when there is no such host the same program is started here, as a process outside IRIS. It stops with the
/// container: run this method again after a restart.
ClassMethod Weather() As %Status
{
    if ##class(%SYSTEM.INetInfo).HostNameToAddr("weather") '= "" return ##class(CrunchCo.Setup).WeatherServer("weather")
    set sc = ##class(CrunchCo.Setup).WeatherServer("localhost")
    if $$$ISERR(sc) || ..WeatherAnswers("localhost") return sc
    do $zf(-100, "/ASYNC /STDOUT=""/tmp/crunchco-weather.log"" /STDERR=""/tmp/crunchco-weather.log""", "env", "WEATHER_DATA="_##class(CrunchCo.Setup).Folder("dataset/humidity_forecast.csv"), "python3", "-I", "-u", ##class(CrunchCo.Setup).Folder("weather/server.py"))
    for try = 1:1:10 { quit:..WeatherAnswers("localhost")  hang 1 }
    return $select(..WeatherAnswers("localhost"): $$$OK, 1: $$$ERROR($$$GeneralError, "The weather service did not start. See /tmp/crunchco-weather.log"))
}

ClassMethod WeatherAnswers(server As %String) As %Boolean
{
    set http = ##class(%Net.HttpRequest).%New(), http.Server = server, http.Port = 8080, http.Timeout = 5
    set sc = http.Get("/v1/forecast?latitude=40&longitude=-76&daily=relative_humidity_2m_max&start_date="_..#ASOFDATE_"&end_date="_..#ASOFDATE)
    return $$$ISOK(sc) && $isobject(http.HttpResponse) && (http.HttpResponse.StatusCode = 200)
}

/// Print whether the install worked, for a person to read. It is ready when every line says ok.
ClassMethod Check()
{
    do ..Line("production CrunchCo.Production is running", ##class(Ens.Director).IsProductionRunning(.name) && (name = "CrunchCo.Production"))
    do ..Line("our own dataset: 380 shipments in CrunchCoSim.CarrierTracking", ..Count("CrunchCoSim.CarrierTracking") = 380)
    set server = ##class(Ens.Config.DefaultSettings).%OpenId("CrunchCo.Production||Weather Service||*||HTTPServer").SettingValue
    do ..Line("the weather service answers at "_server, ..WeatherAnswers(server))
    do ..Line("next lot of PART002 expires on 2027-01-02", ##class(CrunchCo.NextLot).For("PART002").lot.expiryDate = "2027-01-02")
    set issues = ..Count("SC_Data.Issue"), busy = ..Count("SC_Core_Data_Internal.IssueAnalysis", "where status not in ('completed', 'workflow', 'failed', 'terminated')")
    do ..Line(issues_" issues raised, "_busy_" still to analyse", issues && 'busy, "wait a few minutes")
    do ..Line("52 late shipments checked with the carriers", ..Count("SC_Data.Issue", "where triggerObjectId in ('CCInboundLate', 'CCStoreDeliveryOverdue')") = 52, "wait a few minutes")
}

ClassMethod Line(what As %String, good As %Boolean, otherwise As %String = "NOT OK") [ Private ]
{
    write $select(good: "ok", 1: otherwise), ?22, what, !
}

ClassMethod Count(table As %String, where As %String = "") As %Integer [ Private ]
{
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select count(*) as n from "_table_" "_where)
    return $select(rows.%Next(): rows.n, 1: 0)
}

/// Before the classes go: stop the production and take away the web applications. The data in SCO stays.
ClassMethod Remove() As %Status
{
    set sc = $$$OK
    if ##class(Ens.Director).IsProductionRunning(.name) && (name = "CrunchCo.Production") set sc = ##class(Ens.Director).StopProduction(60, 1)
    if $$$ISOK(sc) && ($get(^Ens.AutoStart) = "CrunchCo.Production") set sc = ##class(Ens.Director).SetAutoStart("")
    if $$$ISERR(sc) return sc
    set paths = $listbuild(##class(CrunchCo.Setup).#SIMULATOR, ##class(CrunchCo.Setup).#SCREENS_"/api", ##class(CrunchCo.Setup).#SCREENS)
    new $namespace
    set $namespace = "%SYS"
    for i = 1:1:$listlength(paths) { if ##class(Security.Applications).Exists($list(paths, i)) set sc = ##class(Security.Applications).Delete($list(paths, i)) }
    return sc
}

ClassMethod Command(program As %String, args...) As %Status [ Private ]
{
    set code = $zf(-100, "", program, args...)
    return $select(code = 0: $$$OK, 1: $$$ERROR($$$GeneralError, program_" "_$get(args(1))_" ended with "_code))
}

}
