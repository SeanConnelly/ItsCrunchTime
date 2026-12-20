/// A store order line past its committed ship date by more than the tolerance (KPI CCLateToPack). It is released, or moved up
/// the pick list. The warehouse manager is asked only when two late lines need a component that stock cannot give both.
Class CrunchCo.Process.LateToPack Extends Ens.BusinessProcessBPL [ ClassType = persistent, DependsOn = CrunchCo.Process.Context ]
{

/// Minutes until an outside system that did not answer is asked again.
Property RetryMinutes As %Integer [ InitialExpression = 5 ];

Parameter SETTINGS = "RetryMinutes:Basic";

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='SC.Core.BP.Message.IssueAnalysisRequest' response='Ens.Response' contextsuperclass='CrunchCo.Process.Context' layout='automatic'>
<context>
<property name='line' type='SC.Data.SalesOrderLine' instantiate='0'/>
<property name='basket' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='128'/></parameters></property>
<property name='units' type='%Integer' instantiate='0'/>
<property name='component' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='64'/></parameters></property>
<property name='facts' type='CrunchCo.Rule.PackingFacts' instantiate='1'/>
<property name='verdict' type='%String' instantiate='0'/>
</context>
<sequence>
<scope name='Find out and act'>
<code name='Open the analysis'><![CDATA[ set status = context.Open(request) ]]></code>
<assign name='Order line' property='context.line' value='context.getImpactedObject()' action='set'/>
<code name='Read the line'><![CDATA[
 set line = ##class(CrunchCo.Facts).StoreLine(context.line.uid)
 set context.name = line.store, context.basket = line.basket, context.units = line.units
 set context.component = ##class(CrunchCo.Facts).FoughtOver(line.basketId), context.facts.FoughtOver = (context.component '= "")
 set context.weight.Share = ##class(CrunchCo.Facts).Share(line.units, 10), context.weight.DaysLeft = 0
 set context.analysis.rootCauseAnalysis = line.units_" "_line.basket_" for "_line.store_", committed to ship "_##class(CrunchCo.Facts).Day(line.due)_"."
 set context.analysis.impactAnalysis = $select(context.component = "": "Every component is on hand.", 1: ##class(CrunchCo.Facts).Name(context.component)_" cannot cover every late line.")
 ]]></code>
<rule name='Severity' rule='CrunchCo.Rule.Severity' resultLocation='context.analysis.severity' ruleContext='context.weight'/>
<rule name='Urgency' rule='CrunchCo.Rule.Urgency' resultLocation='context.analysis.urgency' ruleContext='context.weight'/>
<call name='Ask the warehouse system' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.PickQuery'>
<assign property='callrequest.LineId' value='context.line.uid' action='set'/>
</request>
<response type='CrunchCo.Msg.PickState'>
<assign name='State' property='context.facts.State' value='callresponse.State' action='set'/>
</response>
</call>
<code name='Checked'><![CDATA[ set status = context.Checked("Bayline says "_$case(context.facts.State, "NotReleased": "not released to pick.", "Released": "released to pick, not picked yet.", "Shipped": "shipped.", : "it has no record.")) ]]></code>
<rule name='What to do' rule='CrunchCo.Rule.PackingAction' resultLocation='context.verdict' ruleContext='context.facts'/>
<switch name='What to do'>
<case name='Release it' condition='context.verdict = "Release"'>
<call name='Release the pick' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"Release"' action='set'/>
<assign property='callrequest.Reference' value='context.line.uid' action='set'/>
<assign property='callrequest.Units' value='context.units' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Look again tomorrow' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='##class(CrunchCo.Clock).Date(1)' action='set'/>
<assign property='callrequest.Reason' value='"Packing of a released line"' action='set'/>
</request>
</call>
<code name='Save'><![CDATA[
 do context.Found("released", "Released to pick", ##class(CrunchCo.Clock).Date(1)), context.Checked("Release to pick sent to Bayline.")
 set status = context.Save()
 ]]></code>
</case>
<case name='Move it up' condition='context.verdict = "MoveUp"'>
<call name='Move it up the pick list' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"MoveUp"' action='set'/>
<assign property='callrequest.Reference' value='context.line.uid' action='set'/>
<assign property='callrequest.Units' value='context.units' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Look again tomorrow' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='##class(CrunchCo.Clock).Date(1)' action='set'/>
<assign property='callrequest.Reason' value='"Packing of a released line"' action='set'/>
</request>
</call>
<code name='Save'><![CDATA[
 do context.Found("movedUp", "Moved up the pick list", ##class(CrunchCo.Clock).Date(1)), context.Checked("Move up the pick list sent to Bayline.")
 set status = context.Save()
 ]]></code>
</case>
<case name='Two lines need the same component' condition='context.verdict = "Ask"'>
<code name='Two options'><![CDATA[
 do context.Found("decide", ##class(CrunchCo.Facts).Name(context.component)_" cannot cover every late line")
 set status = context.Option(1, "Pack this order first", "Tells Bayline to pick this line before the others.", "Another late order waits for "_##class(CrunchCo.Facts).Name(context.component)_".", 1)
 set status = context.Option(2, "Let it wait", "Nothing is sent. IRIS looks again tomorrow.", context.name_" goes on waiting.")
 set status = context.Save(##class(CrunchCo.Facts).Lookup("WhoIsAsked", "Late to pack"))
 ]]></code>
<call name='Ask' target='@context.role' async='1'>
<request type='EnsLib.Workflow.TaskRequest'>
<assign property='callrequest.%Subject' value='"Late: "_context.units_" "_context.basket_" for "_context.name' action='set'/>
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
<case name='This one first' condition='context.choice = 1'>
<call name='Move it up the pick list' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"MoveUp"' action='set'/>
<assign property='callrequest.Reference' value='context.line.uid' action='set'/>
<assign property='callrequest.Units' value='context.units' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Look again tomorrow' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='##class(CrunchCo.Clock).Date(1)' action='set'/>
<assign property='callrequest.Reason' value='"Packing of a released line"' action='set'/>
</request>
</call>
<code name='Done'><![CDATA[ set status = context.Done("movedUp", "Moved up the pick list.", ##class(CrunchCo.Clock).Date(1)) ]]></code>
</case>
<case name='Let it wait' condition='context.choice = 2'>
<call name='Look again tomorrow' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='##class(CrunchCo.Clock).Date(1)' action='set'/>
<assign property='callrequest.Reason' value='"Another order packed first"' action='set'/>
</request>
</call>
<code name='Done'><![CDATA[ set status = context.Done("waits", "Waiting behind another late order.", ##class(CrunchCo.Clock).Date(1)) ]]></code>
</case>
<default name='Withdrawn'>
<trace name='Withdrawn' value='"The issue closed or was put aside before anyone answered"'/>
</default>
</switch>
</case>
<default name='Shipped, or not known to Bayline'>
<call name='Look again tomorrow' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='##class(CrunchCo.Clock).Date(1)' action='set'/>
<assign property='callrequest.Reason' value='"Shipment record from Bayline"' action='set'/>
</request>
</call>
<code name='Save'><![CDATA[
 do context.Found("shipped", $select(context.verdict = "Shipped": "Shipped. The record comes with the next extract", 1: "Bayline has no record of it"), ##class(CrunchCo.Clock).Date(1))
 set status = context.Save()
 ]]></code>
</default>
</switch>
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
