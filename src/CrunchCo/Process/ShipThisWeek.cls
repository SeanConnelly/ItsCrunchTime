/// A lot that becomes short-dated inside the save window (KPI CCShipThisWeek). When orders and the plan will use all of it in
/// time, the warehouse is told to pick it first. Otherwise the inventory controller is asked.
Class CrunchCo.Process.ShipThisWeek Extends Ens.BusinessProcessBPL [ ClassType = persistent, DependsOn = CrunchCo.Process.Context ]
{

/// Minutes until an outside system that did not answer is asked again.
Property RetryMinutes As %Integer [ InitialExpression = 5 ];

Parameter SETTINGS = "RetryMinutes:Basic";

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='SC.Core.BP.Message.IssueAnalysisRequest' response='Ens.Response' contextsuperclass='CrunchCo.Process.Context' layout='automatic'>
<context>
<property name='lot' type='SC.Data.ProductInventory' instantiate='0'/>
<property name='used' type='%Integer' instantiate='0'/>
<property name='lastDay' type='%String' instantiate='0'/>
<property name='after' type='%String' instantiate='0'/>
<property name='facts' type='CrunchCo.Rule.ExpiryFacts' instantiate='1'/>
<property name='verdict' type='%String' instantiate='0'/>
</context>
<sequence>
<scope name='Find out and act'>
<code name='Open the analysis'><![CDATA[ set status = context.Open(request) ]]></code>
<assign name='Lot' property='context.lot' value='context.getImpactedObject()' action='set'/>
<code name='What will use it in time'><![CDATA[
 set use = ##class(CrunchCo.Facts).UsedInTime(context.lot.uid)
 set context.name = ##class(CrunchCo.Facts).Name(context.lot.productId), context.used = use.used, context.lastDay = use.lastDay, context.after = $zdate($zdateh(use.lastDay, 3) + 1, 3)
 set context.facts.Units = context.lot.quantity, context.facts.Used = use.used
 set context.weight.Share = ##class(CrunchCo.Facts).Share(context.lot.quantity, 2000), context.weight.DaysLeft = use.days - 1
 set context.analysis.rootCauseAnalysis = ##class(CrunchCo.Facts).Number(context.lot.quantity)_" "_context.name_", expiring "_##class(CrunchCo.Facts).Day(context.lot.expirationDate)_". The last day stores take them is "_$select(use.lastDay = ##class(CrunchCo.Clock).Date(): "today, ", 1: "")_##class(CrunchCo.Facts).Day(use.lastDay)_"."
 set context.analysis.impactAnalysis = "Orders and the plan use "_##class(CrunchCo.Facts).Number(use.used)_" of them by then."
 set status = context.Checked("Store orders and the plan to "_##class(CrunchCo.Facts).Day(use.lastDay)_" read.")
 ]]></code>
<rule name='Severity' rule='CrunchCo.Rule.Severity' resultLocation='context.analysis.severity' ruleContext='context.weight'/>
<rule name='Urgency' rule='CrunchCo.Rule.Urgency' resultLocation='context.analysis.urgency' ruleContext='context.weight'/>
<rule name='What to do' rule='CrunchCo.Rule.ExpiryAction' resultLocation='context.verdict' ruleContext='context.facts'/>
<if name='Will all of it be used?' condition='context.verdict = "PickFirst"'>
<true>
<call name='Pick it first' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"PickFirst"' action='set'/>
<assign property='callrequest.Reference' value='context.lot.uid' action='set'/>
<assign property='callrequest.Units' value='context.lot.quantity' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Look again after that day' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='context.after' action='set'/>
<assign property='callrequest.Reason' value='"Use of the lot"' action='set'/>
</request>
</call>
<code name='Save'><![CDATA[
 do context.Found("pickFirst", "Pick-first sent to Bayline", context.after), context.Checked("Pick-first sent to Bayline.")
 set status = context.Save()
 ]]></code>
</true>
<false>
<code name='Two options'><![CDATA[
 do context.Found("decide", ##class(CrunchCo.Facts).Number(context.lot.quantity - context.used)_" units have no order")
 set status = context.Option(1, "Pick first what orders allow", "Tells Bayline to pick "_##class(CrunchCo.Facts).Number(context.used)_" units of this lot first.", "None. The other "_##class(CrunchCo.Facts).Number(context.lot.quantity - context.used)_" units become short-dated with either option.", (context.used > 0), , "Orders and the plan can take "_##class(CrunchCo.Facts).Number(context.used)_" units of it in time.")
 set status = context.Option(2, "Hold for head office", "Tells Bayline to set the lot aside. It is in the weekly report.", $select(context.used: "The "_##class(CrunchCo.Facts).Number(context.used)_" units orders could take are not picked either.", 1: "None of it is picked until head office decides."), (context.used = 0), , "No order or plan can take any of it in time.")
 set status = context.Save(##class(CrunchCo.Facts).Lookup("WhoIsAsked", "Ship this week"))
 ]]></code>
<call name='Ask' target='@context.role' async='1'>
<request type='EnsLib.Workflow.TaskRequest'>
<assign property='callrequest.%Subject' value='"No order for all of: "_context.name' action='set'/>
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
<case name='Pick first' condition='context.choice = 1'>
<call name='Pick it first' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"PickFirst"' action='set'/>
<assign property='callrequest.Reference' value='context.lot.uid' action='set'/>
<assign property='callrequest.Units' value='context.used' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Look again after that day' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='context.after' action='set'/>
<assign property='callrequest.Reason' value='"Use of the lot"' action='set'/>
</request>
</call>
<code name='Done'><![CDATA[ set status = context.Done("pickFirst", "Pick-first sent to Bayline.", context.after) ]]></code>
</case>
<case name='Hold' condition='context.choice = 2'>
<call name='Set it aside' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"SetAside"' action='set'/>
<assign property='callrequest.Reference' value='context.lot.uid' action='set'/>
<assign property='callrequest.Units' value='context.lot.quantity' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Look again after that day' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='context.after' action='set'/>
<assign property='callrequest.Reason' value='"Decision of head office"' action='set'/>
</request>
</call>
<code name='Done'><![CDATA[ set status = context.Done("setAside", "Set aside for head office.", context.after) ]]></code>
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
