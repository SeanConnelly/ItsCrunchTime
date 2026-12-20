/// Bring the humid spells of a warehouse in line with its readings.
Class CrunchCo.Msg.SpellCheck Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

Property Location As %String(MAXLEN = 64);

}
