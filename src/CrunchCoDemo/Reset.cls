Include %occStatus

/// Puts the demo back to its installed state once a visitor has changed something and then left it alone.
/// <p>The task runs every <parameter>EVERY</parameter> minutes. It counts what visitors do: the requests the screens
/// send into the production (items <i>Screens</i> and <i>Humidity Sensor</i>), the decisions a person made (the
/// answers of the workflow role queues) and the settings changed. When those counts have not moved for <parameter>QUIET</parameter> minutes
/// and are not all zero, it resets: the settings go back to their installed values and
/// <class>CrunchCo.Reset</class> restores the data. SCO raises the issues again within a few minutes.</p>
Class CrunchCoDemo.Reset Extends %SYS.Task.Definition
{

Parameter TaskName = "Crunch Time demo reset";

/// Minutes between two looks.
Parameter EVERY = 5;

/// Minutes without a visitor's change before the reset.
Parameter QUIET = 30;

Method OnTask() As %Status
{
    return ..Check()
}

/// One look. <var>now</var>, for tests: the time in seconds since 31 Dec 1840 (see <method>Seconds</method>).
ClassMethod Check(now As %Integer = "") As %Status
{
    if now = "" set now = ..Seconds($horolog)
    set counts = ..Counts()
    if counts '= $get(^CrunchCoDemo("counts")) set ^CrunchCoDemo("counts") = counts, ^CrunchCoDemo("changed") = now
    if '..Changed(counts) return $$$OK
    if now - $get(^CrunchCoDemo("changed"), now) < (..#QUIET * 60) return $$$OK
    return ..Reset()
}

/// What visitors have done since the last reset, as "requests,tasks,settings".
ClassMethod Counts() As %String
{
    set requests = ..Count("select count(*) as n from Ens.MessageHeader where SourceConfigName in ('Screens', 'Humidity Sensor')")
    // a workflow role's queue answers only when a person has decided
    set tasks = ..Count("select count(*) as n from Ens.MessageHeader where SourceConfigName in (select Name from Ens_Config.Item where Production = 'CrunchCo.Production' and ClassName = 'EnsLib.Workflow.Operation')")
    set settings = ..Count("select count(*) as n from CrunchCo.SettingChange")
    return requests_","_tasks_","_settings
}

ClassMethod Changed(counts As %String) As %Boolean
{
    return $translate(counts, ",0") '= ""
}

/// Back to the installed state now.
ClassMethod Reset() As %Status
{
    set sc = ..Settings()
    if $$$ISOK(sc) set sc = ##class(CrunchCo.Reset).Restore(##class(CrunchCo.Package).#ASOFDATE)
    if $$$ISERR(sc) return sc
    set ^CrunchCoDemo("counts") = ..Counts(), ^CrunchCoDemo("reset") = $zdatetime($horolog, 3)
    return $$$OK
}

/// Every setting a visitor changed goes back to the value before the first change, newest change first.
ClassMethod Settings() As %Status
{
    set rs = ##class(%SQL.Statement).%ExecDirect(, "select ID, name, was from CrunchCo.SettingChange order by ID desc"), sc = $$$OK
    while rs.%Next() && $$$ISOK(sc) {
        set name = rs.%Get("name"), was = rs.%Get("was")
        if name [ ":" {
            set sc = ##class(Ens.Util.LookupTable).%UpdateValue($piece(name, ":"), $piece(name, ":", 2, *), was, 1)
        } else {
            set sc = ##class(CrunchCo.Settings).Set(name, was)
        }
        if $$$ISOK(sc) set sc = ##class(CrunchCo.SettingChange).%DeleteId(rs.%Get("ID"))
    }
    return sc
}

/// Schedule the task, once.
ClassMethod Schedule() As %Status
{
    set name = ..#TaskName
    new $namespace
    set $namespace = "%SYS"
    if ##class(%SYS.Task).FindId(name) '= "" return $$$OK
    set task = ##class(%SYS.Task).%New()
    set task.Name = name, task.NameSpace = "SC", task.TaskClass = "CrunchCoDemo.Reset", task.RunAsUser = "superuser"
    set task.Description = "Puts the online demo back to its installed state "_..#QUIET_" minutes after a visitor's last change."
    // without a start date the first run is tomorrow
    set task.StartDate = +$horolog, task.TimePeriod = 0, task.TimePeriodEvery = 1, task.DailyFrequency = 1, task.DailyFrequencyTime = 0
    set task.DailyIncrement = ..#EVERY, task.DailyStartTime = 0, task.DailyEndTime = 86399
    return task.%Save()
}

ClassMethod Count(sql As %String) As %Integer [ Private ]
{
    set rs = ##class(%SQL.Statement).%ExecDirect(, sql)
    return $select(rs.%Next(): +rs.%Get("n"), 1: 0)
}

ClassMethod Seconds(h As %String) As %Integer [ Private ]
{
    return ($piece(h, ",") * 86400) + $piece(h, ",", 2)
}

}
