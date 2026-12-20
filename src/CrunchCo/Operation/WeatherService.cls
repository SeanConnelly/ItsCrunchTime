/// The weather service: the humidity forecast for a place. The request and the reply are those of Open-Meteo
/// (https://open-meteo.com/en/docs).
Class CrunchCo.Operation.WeatherService Extends CrunchCo.Operation.Http
{

Method Fetch(request As CrunchCo.Msg.ForecastQuery, Output response As CrunchCo.Msg.Forecast) As %Status
{
    set response = ##class(CrunchCo.Msg.Forecast).%New(), reply = ##class(CrunchCo.Msg.WeatherReply).%New()
    set query = "latitude="_request.Latitude_"&longitude="_request.Longitude_"&daily=relative_humidity_2m_max&timezone=auto"
    set sc = ..Send("GET", "/forecast?"_query_"&start_date="_request.From_"&end_date="_request.To, , reply)
    if $$$ISERR(sc) return sc
    for i = 1:1:$select($isobject(reply.Daily): reply.Daily.Dates.Count(), 1: 0) {
        continue:reply.Daily.Humidity.GetAt(i)=""
        set day = ##class(CrunchCo.Msg.ForecastDay).%New(), day.Date = reply.Daily.Dates.GetAt(i), day.Percent = reply.Daily.Humidity.GetAt(i)
        do response.Days.Insert(day)
    }
    return $select(response.Days.Count(): $$$OK, 1: $$$ERROR($$$GeneralError, "The weather service gave no humidity for these days"))
}

XData MessageMap
{
<MapItems>
  <MapItem MessageType="CrunchCo.Msg.ForecastQuery"><Method>Fetch</Method></MapItem>
</MapItems>
}

}
