/// To the warehouse system: how many units of this component can ship?
Class CrunchCo.Msg.StockQuery Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property ComponentId As %String(%JSONFIELDNAME = "component", MAXLEN = 64);

}
