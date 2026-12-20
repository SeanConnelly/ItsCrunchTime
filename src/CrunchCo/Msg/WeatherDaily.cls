/// The daily values in a reply of the weather service: a list of dates, and a list of values in the same order.
Class CrunchCo.Msg.WeatherDaily Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property Dates As list Of %String(%JSONFIELDNAME = "time");

/// The highest relative humidity of each day, in percent.
Property Humidity As list Of %Numeric(%JSONFIELDNAME = "relative_humidity_2m_max");

}
