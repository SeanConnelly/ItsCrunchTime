/// To the warehouse system: has this store order line been released to pick?
Class CrunchCo.Msg.PickQuery Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property LineId As %String(%JSONFIELDNAME = "orderLine", MAXLEN = 64);

}
