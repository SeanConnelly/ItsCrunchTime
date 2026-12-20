/// To the weather service: the humidity forecast for a place.
Class CrunchCo.Msg.ForecastQuery Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property Latitude As %Numeric(%JSONFIELDNAME = "latitude");

Property Longitude As %Numeric(%JSONFIELDNAME = "longitude");

/// The first and the last day of the forecast, YYYY-MM-DD.
Property From As %String(%JSONFIELDNAME = "from", MAXLEN = 10);

Property To As %String(%JSONFIELDNAME = "to", MAXLEN = 10);

}
