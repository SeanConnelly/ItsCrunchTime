/// Days of humidity to keep.
Class CrunchCo.Msg.HumidityDays Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property Location As %String(MAXLEN = 64);

/// Forecast or Measured.
Property Kind As %String(MAXLEN = 16);

Property Days As list Of CrunchCo.Msg.ForecastDay;

}
