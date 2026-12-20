/// Look at the humidity of a warehouse: fetch the forecast, or take in a reading of its sensor.
Class CrunchCo.Msg.HumidityCheck Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property Location As %String(%JSONFIELDNAME = "location", MAXLEN = 64);

/// The reading in percent. Blank: fetch the forecast.
Property Measured As %Numeric(%JSONFIELDNAME = "humidity");

}
