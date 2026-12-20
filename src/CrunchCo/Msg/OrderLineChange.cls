/// Change an order line: a new ship date, or cancel what has not shipped.
Class CrunchCo.Msg.OrderLineChange Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property LineId As %String(%JSONFIELDNAME = "orderLine", MAXLEN = 64);

Property Kind As %String(%JSONFIELDNAME = "kind", VALUELIST = ",Date,Cancel");

Property ShipDate As %String(%JSONFIELDNAME = "shipDate", MAXLEN = 10);

}
