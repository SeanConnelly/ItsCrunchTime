/// The call action of both Scenario Analysis templates: SCO starts it when a run is resolved. An order line to bring forward is
/// asked of its supplier; order lines to cancel go to Ledgerline, one message each, and are closed in SCO.
Class CrunchCo.Process.CarryOutOption Extends Ens.BusinessProcessBPL [ ClassType = persistent ]
{

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='SC.Core.BP.Message.CallActionRequest' response='Ens.Response' layout='automatic'>
<context>
<property name='rule' type='%String' instantiate='0'/>
<property name='value' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='128'/></parameters></property>
<property name='issueUid' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='64'/></parameters></property>
<property name='process' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='64'/></parameters></property>
<property name='needBy' type='%String' instantiate='0'/>
<property name='lines' type='%ListOfDataTypes' instantiate='0'/>
<property name='key' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='16'/></parameters></property>
<property name='supplierId' type='%String' instantiate='0'/>
<property name='component' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='128'/></parameters></property>
<property name='units' type='%Integer' instantiate='0'/>
<property name='shipBy' type='%String' instantiate='0'/>
<property name='result' type='%Status' instantiate='0'/>
</context>
<sequence>
<scope name='Carry it out'>
<code name='What was chosen'><![CDATA[
 set context.rule = $zstrip($piece(request.transformationRuleName, "("), "<>W"), context.result = 1
 set status = ##class(CrunchCo.Scenario.Chosen).Read(request.scenarioAnalysisId, request.contextId, context)
 ]]></code>
<switch name='Which change'>
<case name='Bring a line forward' condition='context.rule = "CCBringForward"'>
<call name='Ask the supplier and wait' target='Await Supplier Reply' async='1'>
<request type='CrunchCo.Msg.SupplierRequest'>
<assign property='callrequest.LineId' value='context.value' action='set'/>
<assign property='callrequest.SupplierId' value='context.supplierId' action='set'/>
<assign property='callrequest.Component' value='context.component' action='set'/>
<assign property='callrequest.Units' value='context.units' action='set'/>
<assign property='callrequest.Ask' value='"BringForward"' action='set'/>
<assign property='callrequest.ShipBy' value='context.shipBy' action='set'/>
<assign property='callrequest.IssueUid' value='context.issueUid' action='set'/>
<assign property='callrequest.ProcessName' value='context.process' action='set'/>
<assign property='callrequest.Reason' value='"Reply from the supplier"' action='set'/>
</request>
</call>
</case>
<case name='Cancel lines' condition='context.rule = "CCCancelLines"'>
<foreach name='Each line' property='context.lines' key='context.key'>
<call name='Cancel the line' target='Order Line Date' async='0'>
<request type='CrunchCo.Msg.OrderLineChange'>
<assign property='callrequest.LineId' value='context.lines.GetAt(context.key)' action='set'/>
<assign property='callrequest.Kind' value='"Cancel"' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
</foreach>
</case>
</switch>
<faulthandlers>
<catchall name='It failed'>
<code name='Keep the error'><![CDATA[ set context.result = ..%Context.%LastError ]]></code>
</catchall>
</faulthandlers>
</scope>
<code name='Tell Scenario Analysis'><![CDATA[ do ##class(SC.Core.Analytics.SAM.API.ScenarioAnalysisApiImpl).CallActionStatus(request.scenarioAnalysisId, context.result, $select(context.result: "Done", 1: $system.Status.GetErrorText(context.result))) ]]></code>
</sequence>
</process>
}

}
