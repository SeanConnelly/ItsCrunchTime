/// From the weather service: relative humidity for each of the next days.
Class CrunchCo.Msg.Forecast Extends (Ens.Response, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property Days As list Of CrunchCo.Msg.ForecastDay(%JSONFIELDNAME = "days");

}
