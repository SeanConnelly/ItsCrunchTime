/// A lot past its expiry date with units on hand (KPI CCExpired). One approval covers the lots the person ticks; SCO
/// holds one issue and one task for each.
Class CrunchCo.Process.ExpiredStock Extends Ens.BusinessProcessBPL [ ClassType = persistent, DependsOn = CrunchCo.Process.Context ]
{

/// Days until a lot held for a count is looked at again.
Property CountDays As %Integer [ InitialExpression = 3 ];

/// Minutes until an outside system that did not answer is asked again.
Property RetryMinutes As %Integer [ InitialExpression = 5 ];

Parameter SETTINGS = "CountDays:Basic,RetryMinutes:Basic";

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='SC.Core.BP.Message.IssueAnalysisRequest' response='Ens.Response' contextsuperclass='CrunchCo.Process.Context' layout='automatic'>
<context>
<property name='lot' type='SC.Data.ProductInventory' instantiate='0'/>
<property name='cost' type='%Numeric' instantiate='0'/>
<property name='state' type='%String' instantiate='0'/>
</context>
<sequence>
<scope name='Find out and act'>
<code name='Open the analysis'><![CDATA[ set status = context.Open(request) ]]></code>
<assign name='Lot' property='context.lot' value='context.getImpactedObject()' action='set'/>
<code name='Read the lot'><![CDATA[
 set context.name = ##class(CrunchCo.Facts).Name(context.lot.productId)
 set context.cost = context.lot.quantity * ##class(CrunchCo.Facts).UnitCost(context.lot.productId)
 set context.weight.Share = ##class(CrunchCo.Facts).ShareOfExpired(context.lot.quantity)
 set context.analysis.rootCauseAnalysis = ##class(CrunchCo.Facts).Number(context.lot.quantity)_" "_context.name_", expired "_##class(CrunchCo.Facts).Day(context.lot.expirationDate)_"."
 set context.analysis.impactAnalysis = "$"_##class(CrunchCo.Facts).Number(context.cost)
 ]]></code>
<rule name='Severity' rule='CrunchCo.Rule.Severity' resultLocation='context.analysis.severity' ruleContext='context.weight'/>
<rule name='Urgency' rule='CrunchCo.Rule.Urgency' resultLocation='context.analysis.urgency' ruleContext='context.weight'/>
<call name='Ask the warehouse system' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.LotQuery'>
<assign property='callrequest.LotId' value='context.lot.uid' action='set'/>
</request>
<response type='CrunchCo.Msg.LotState'>
<assign name='State' property='context.state' value='$select(callresponse.Found: callresponse.State, 1: "Unknown")' action='set'/>
</response>
</call>
<code name='Checked'><![CDATA[ set status = context.Checked($select(context.state = "Blocked": "Blocked from picking in Bayline.", 1: "Bayline status: "_$zconvert(context.state, "L")_".")) ]]></code>
<if name='Already scrapped?' condition='context.state = "Scrapped"'>
<true>
<call name='Take it out of stock' target='Stock Records' async='0'>
<request type='CrunchCo.Msg.StockChange'>
<assign property='callrequest.LotId' value='context.lot.uid' action='set'/>
<assign property='callrequest.Units' value='0' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
<code name='Save'><![CDATA[
 do context.Found("written", "Already scrapped in Bayline. Taken out of stock.")
 set status = context.Save()
 ]]></code>
</true>
<false>
<code name='Two options'><![CDATA[
 do context.Found("decide", "Bayline: "_$zconvert(context.state, "L"))
 set status = context.Option(1, "Write off", "Posts the write-off to Ledgerline and sends a scrap instruction to Bayline.", "$"_##class(CrunchCo.Facts).Number(context.cost)_" of stock is written off.", 1, {"value":(context.cost)})
 set status = context.Option(2, "Hold for a count", "Keeps the lot in the stock records until a count on "_##class(CrunchCo.Facts).Day(##class(CrunchCo.Clock).Date(process.CountDays))_".", "The expired units stay on the shelf until then.")
 set status = context.Save(##class(CrunchCo.Facts).Lookup("WhoIsAsked", "Expired stock"))
 ]]></code>
<call name='Ask' target='@context.role' async='1'>
<request type='EnsLib.Workflow.TaskRequest'>
<assign property='callrequest.%Subject' value='"Expired: "_context.name' action='set'/>
<assign property='callrequest.%Message' value='context.analysis.rootCauseAnalysis' action='set'/>
<assign property='callrequest.%Actions' value='"1,2"' action='set'/>
</request>
<response type='EnsLib.Workflow.TaskResponse'>
<assign name='The choice' property='context.choice' value='callresponse.%Action' action='set'/>
</response>
</call>
<sync name='Wait for the answer' calls='Ask' type='all'/>
<while name='SCO has not noted the answer yet?' condition='(context.choice &gt; 0) &amp;&amp; (context.Noted() = 0) &amp;&amp; (context.waits &lt; 20)'>
<delay name='Give it a moment' duration='"PT1S"'/>
<assign name='Waits' property='context.waits' value='context.waits + 1' action='set'/>
</while>
<switch name='Answer'>
<case name='Write off' condition='context.choice = 1'>
<call name='Post the loss' target='Purchasing System' async='0'>
<request type='CrunchCo.Msg.WriteOff'>
<assign property='callrequest.LotId' value='context.lot.uid' action='set'/>
<assign property='callrequest.ComponentId' value='context.lot.productId' action='set'/>
<assign property='callrequest.Units' value='context.lot.quantity' action='set'/>
<assign property='callrequest.Value' value='context.cost' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Tell the warehouse to scrap it' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"Scrap"' action='set'/>
<assign property='callrequest.Reference' value='context.lot.uid' action='set'/>
<assign property='callrequest.Units' value='context.lot.quantity' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Take it out of stock' target='Stock Records' async='0'>
<request type='CrunchCo.Msg.StockChange'>
<assign property='callrequest.LotId' value='context.lot.uid' action='set'/>
<assign property='callrequest.Units' value='0' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
<code name='Done'><![CDATA[ set status = context.Done("written", "Write-off sent to Ledgerline. Scrap instruction sent to Bayline.") ]]></code>
</case>
<case name='Hold for a count' condition='context.choice = 2'>
<call name='Look again after the count' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='##class(CrunchCo.Clock).Date(process.CountDays)' action='set'/>
<assign property='callrequest.Reason' value='"Count of the lot"' action='set'/>
</request>
</call>
<code name='Done'><![CDATA[ set status = context.Done("held", "Held for a count.", ##class(CrunchCo.Clock).Date(process.CountDays)) ]]></code>
</case>
<default name='Withdrawn'>
<trace name='Withdrawn' value='"The issue closed or was put aside before anyone answered"'/>
</default>
</switch>
</false>
</if>
<faulthandlers>
<catchall name='No answer, or it failed'>
<code name='Say so'><![CDATA[ set status = context.Stopped(..%Context.%LastError) ]]></code>
<call name='Try again later' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Minutes' value='process.RetryMinutes' action='set'/>
</request>
</call>
</catchall>
</faulthandlers>
</scope>
</sequence>
</process>
}

}
