/// An outside system's own reference for what it was told.
Class CrunchCo.Msg.Receipt Extends (Ens.Response, %JSON.Adaptor)
{

/// Another system may send more than is used here.
Parameter %JSONIGNOREINVALIDFIELD = 1;

Property Reference As %String(%JSONFIELDNAME = "reference", MAXLEN = 64);

}
