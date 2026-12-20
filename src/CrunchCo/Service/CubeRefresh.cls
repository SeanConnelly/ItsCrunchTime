/// Keeps the cubes in package CrunchCo.Cube current, so that SCO's KPI step (SC_MasterTask, every minute) counts
/// what the records say now. SCO's own SynchCube does not refresh cubes of ours.
/// <p>On each call interval it compares one signature of everything the cubes depend on (settings, the day, the
/// tables' row counts and latest change times) with the last one; when it differs it re-processes the facts
/// whose values changed, in place (<class>CrunchCo.Cubes</class>).</p>
/// <p>Setting: Call Interval (seconds) on the item. A record written by an operation reaches the KPI within one
/// interval plus SCO's next run.</p>
Class CrunchCo.Service.CubeRefresh Extends Ens.BusinessService
{

Parameter ADAPTER = "Ens.InboundAdapter";

Method OnProcessInput(pInput As %RegisteredObject, Output pOutput As %RegisteredObject) As %Status
{
    set started = $zhorolog
    set sc = ##class(CrunchCo.Cubes).RefreshIfChanged(.changed)
    if changed $$$LOGINFO("Cubes refreshed: "_changed_" facts in "_$fnumber($zhorolog - started, "", 1)_" seconds")
    return sc
}

}
