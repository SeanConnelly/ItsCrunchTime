/// One day of a forecast.
Class CrunchCo.Msg.ForecastDay Extends (%SerialObject, %JSON.Adaptor)
{

Property Date As %String(%JSONFIELDNAME = "date", MAXLEN = 10);

/// The highest relative humidity of the day, in percent.
Property Percent As %Numeric(%JSONFIELDNAME = "humidity", SCALE = 1);

}
