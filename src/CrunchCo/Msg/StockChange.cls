/// To SCO's stock records: a lot's new quantity or status. An empty value is left as it is.
Class CrunchCo.Msg.StockChange Extends (Ens.Request, %JSON.Adaptor)
{

Property LotId As %String(MAXLEN = 64);

Property Units As %Integer;

Property Status As %String(MAXLEN = 32);

}
