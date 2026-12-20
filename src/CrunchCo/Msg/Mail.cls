/// A message to someone outside the warehouse.
Class CrunchCo.Msg.Mail Extends (Ens.Request, %JSON.Adaptor)
{

Parameter %JSONIGNOREINVALIDFIELD = 1;

/// A store, or "Head office". The address is in the lookup table MailAddress.
Property Recipient As %String(MAXLEN = 128);

Property Subject As %String(MAXLEN = 256);

Property Text As %String(MAXLEN = 32000);

Property SentAt As %String(MAXLEN = 19);

}
