/// To the warehouse system: what is the state of this lot?
Class CrunchCo.Msg.LotQuery Extends (Ens.Request, %JSON.Adaptor)
{

Property LotId As %String(%JSONFIELDNAME = "lot", MAXLEN = 64);

}
