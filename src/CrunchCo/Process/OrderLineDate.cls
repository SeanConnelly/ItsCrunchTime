/// A supplier's date for an order line, or a cancellation: to Ledgerline, then to the line in SCO.
Class CrunchCo.Process.OrderLineDate Extends Ens.BusinessProcessBPL [ ClassType = persistent ]
{

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='CrunchCo.Msg.OrderLineChange' response='Ens.Response' layout='automatic'>
<context>
</context>
<sequence>
<call name='Tell the purchasing system' target='Purchasing System' async='0'>
<request type='CrunchCo.Msg.OrderLineChange'>
<assign property='callrequest.LineId' value='request.LineId' action='set'/>
<assign property='callrequest.Kind' value='request.Kind' action='set'/>
<assign property='callrequest.ShipDate' value='request.ShipDate' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Record it in SCO' target='Order Records' async='0'>
<request type='CrunchCo.Msg.OrderLineChange'>
<assign property='callrequest.LineId' value='request.LineId' action='set'/>
<assign property='callrequest.Kind' value='request.Kind' action='set'/>
<assign property='callrequest.ShipDate' value='request.ShipDate' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
</sequence>
</process>
}

}
