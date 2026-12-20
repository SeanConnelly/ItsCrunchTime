/// Has the humidity forecast of every warehouse fetched, each Call Interval and when the day changes.
Class CrunchCo.Service.HumidityForecast Extends Ens.BusinessService
{

Parameter ADAPTER = "Ens.InboundAdapter";

/// Hours between forecasts.
Property EveryHours As %Integer [ InitialExpression = 6 ];

Property SpellProcess As Ens.DataType.ConfigName [ InitialExpression = "Humidity Spells" ];

Parameter SETTINGS = "EveryHours:Basic,SpellProcess:Basic:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}";

Method OnProcessInput(pInput As %RegisteredObject, Output pOutput As %RegisteredObject) As %Status
{
    set sc = $$$OK
    if (..%LastDay = ##class(CrunchCo.Clock).Date()) && (($zhorolog - ..%LastRun) < (..EveryHours * 3600)) return $$$OK
    set places = ##class(%SQL.Statement).%ExecDirect(, "select uid from SC_Data.Location where type = ?", "Warehouse")
    while places.%Next() && $$$ISOK(sc) {
        set check = ##class(CrunchCo.Msg.HumidityCheck).%New(), check.Location = places.%Get("uid")
        set sc = ..SendRequestAsync(..SpellProcess, check)
    }
    if $$$ISOK(sc) set ..%LastDay = ##class(CrunchCo.Clock).Date(), ..%LastRun = $zhorolog
    return sc
}

/// When it last ran. Kept for the life of the job; a restart fetches a forecast.
Property %LastDay As %String;

Property %LastRun As %Numeric [ InitialExpression = 0 ];

}
