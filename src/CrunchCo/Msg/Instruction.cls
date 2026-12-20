/// To the warehouse system or a carrier: do this. The kinds for a carrier are Trace and Claim.
Class CrunchCo.Msg.Instruction Extends (Ens.Request, %JSON.Adaptor)
{

Property Kind As %String(%JSONFIELDNAME = "kind", MAXLEN = 32, VALUELIST = ",Scrap,PickFirst,SetAside,Release,MoveUp,Replace,Reorder,BookIn,Handling,Reserve,Trace,Claim");

/// The lot, order line, component or location it is about.
Property Reference As %String(%JSONFIELDNAME = "reference", MAXLEN = 64);

Property Units As %Integer(%JSONFIELDNAME = "units");

Property Text As %String(%JSONFIELDNAME = "text", MAXLEN = 512);

}
