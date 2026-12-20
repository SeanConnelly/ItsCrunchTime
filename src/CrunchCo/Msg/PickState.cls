/// From the warehouse system: where a store order line stands.
Class CrunchCo.Msg.PickState Extends (Ens.Response, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

/// NotReleased, Released (waiting to be picked) or Shipped. Blank when it has no record.
Property State As %String(%JSONFIELDNAME = "state", MAXLEN = 32);

}
