/// To the purchasing system: post the loss of a lot.
Class CrunchCo.Msg.WriteOff Extends (Ens.Request, %JSON.Adaptor)
{

Property LotId As %String(%JSONFIELDNAME = "lot", MAXLEN = 64);

Property ComponentId As %String(%JSONFIELDNAME = "component", MAXLEN = 64);

Property Units As %Integer(%JSONFIELDNAME = "units");

Property Value As %Numeric(%JSONFIELDNAME = "value", SCALE = 2);

}
