/// Carries out what head office decided about the short-dated stock of a component, lot by lot: set aside for a discount sale or
/// a donation, or write off.
Class CrunchCo.Process.HeadOfficeDecision Extends Ens.BusinessProcessBPL [ ClassType = persistent ]
{

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='CrunchCo.Msg.HeadOfficeDecision' response='Ens.Response' layout='automatic'>
<context>
<property name='lots' type='%ListOfDataTypes' instantiate='0'/>
<property name='key' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='16'/></parameters></property>
<property name='lot' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='64'/></parameters></property>
<property name='units' type='%Integer' instantiate='0'/>
</context>
<sequence>
<code name='The lots'><![CDATA[ set context.lots = ##class(CrunchCo.Facts).ShortDatedLots(request.ComponentId) ]]></code>
<foreach name='Each lot' property='context.lots' key='context.key'>
<code name='Lot'><![CDATA[ set context.lot = context.lots.GetAt(context.key), context.units = ##class(CrunchCo.Facts).Value("ProductInventory", context.lot, "quantity") ]]></code>
<if name='Write off?' condition='request.Decision = "WriteOff"'>
<true>
<call name='Post the loss' target='Purchasing System' async='0'>
<request type='CrunchCo.Msg.WriteOff'>
<assign property='callrequest.LotId' value='context.lot' action='set'/>
<assign property='callrequest.ComponentId' value='request.ComponentId' action='set'/>
<assign property='callrequest.Units' value='context.units' action='set'/>
<assign property='callrequest.Value' value='context.units * ##class(CrunchCo.Facts).UnitCost(request.ComponentId)' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Scrap the lot' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"Scrap"' action='set'/>
<assign property='callrequest.Reference' value='context.lot' action='set'/>
<assign property='callrequest.Units' value='context.units' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Take it out of stock' target='Stock Records' async='0'>
<request type='CrunchCo.Msg.StockChange'>
<assign property='callrequest.LotId' value='context.lot' action='set'/>
<assign property='callrequest.Units' value='0' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
</true>
<false>
<call name='Set the lot aside' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"SetAside"' action='set'/>
<assign property='callrequest.Reference' value='context.lot' action='set'/>
<assign property='callrequest.Units' value='context.units' action='set'/>
<assign property='callrequest.Text' value='$case(request.Decision, "Discount": "Sell at a discount", "Donate": "Donate", : request.Decision)' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Hold it in SCO' target='Stock Records' async='0'>
<request type='CrunchCo.Msg.StockChange'>
<assign property='callrequest.LotId' value='context.lot' action='set'/>
<assign property='callrequest.Status' value='"Hold"' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
</false>
</if>
</foreach>
</sequence>
</process>
}

}
