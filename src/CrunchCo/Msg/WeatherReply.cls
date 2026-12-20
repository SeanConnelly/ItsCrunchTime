/// The reply of the weather service, in the form Open-Meteo gives it.
Class CrunchCo.Msg.WeatherReply Extends (%RegisteredObject, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property Daily As CrunchCo.Msg.WeatherDaily(%JSONFIELDNAME = "daily");

}
