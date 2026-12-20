/// From the warehouse system: the state of a lot. Blocked: expired, cannot be picked. Scrapped: already gone.
Class CrunchCo.Msg.LotState Extends (Ens.Response, %JSON.Adaptor)
{

/// Another system may send more than is used here.
Parameter %JSONIGNOREINVALIDFIELD = 1;

Property Found As %Boolean(%JSONINCLUDE = "none") [ InitialExpression = 1 ];

Property State As %String(%JSONFIELDNAME = "state", MAXLEN = 32);

Property Units As %Integer(%JSONFIELDNAME = "units");

}
