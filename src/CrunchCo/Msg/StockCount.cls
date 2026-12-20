/// From the warehouse system: units on hand that can ship.
Class CrunchCo.Msg.StockCount Extends (Ens.Response, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property Units As %Integer(%JSONFIELDNAME = "units");

}
