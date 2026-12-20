/// A component with open order lines that are not needed (KPI CCComponentOver, <class>CrunchCo.OrderRules</class>). Scenario
/// Analysis works out what is saved and which baskets could wait when those lines are cancelled, also those that only keep the
/// minimum stock, all the lines to review as well, or none. The buyer chooses. The lines are checked again before anything is sent.
Class CrunchCo.Process.ComponentOver Extends Ens.BusinessProcessBPL [ ClassType = persistent, DependsOn = CrunchCo.Process.Context ]
{

/// Days until a component that was left over is looked at again.
Property LookAgainDays As %Integer [ InitialExpression = 7 ];

/// Minutes until an outside system that did not answer is asked again.
Property RetryMinutes As %Integer [ InitialExpression = 5 ];

Parameter SETTINGS = "LookAgainDays:Basic,RetryMinutes:Basic";

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='SC.Core.BP.Message.IssueAnalysisRequest' response='Ens.Response' contextsuperclass='CrunchCo.Process.Context' layout='automatic'>
<context>
<property name='component' type='SC.Data.Product' instantiate='0'/>
<property name='start' type='CrunchCo.Msg.ScenarioStart' instantiate='0'/>
<property name='run' type='CrunchCo.Msg.ScenarioRun' instantiate='0'/>
<property name='answers' type='%String' instantiate='0'/>
<property name='looks' type='%Integer' initialexpression='0' instantiate='0'/>
<property name='sent' type='%Integer' initialexpression='0' instantiate='0'/>
</context>
<sequence>
<scope name='Find out and act'>
<code name='Open the analysis'><![CDATA[ set status = context.Open(request) ]]></code>
<assign name='Component' property='context.component' value='context.getImpactedObject()' action='set'/>
<code name='Supply and need'><![CDATA[
 set context.name = context.component.name, part = context.component.uid, rows = ##class(CrunchCo.OrderAdvice).Rows(part), (first, onOrder) = ""
 while rows.%Next() { set onOrder = onOrder + rows.%Get("Units") set:(first="")&&(rows.%Get("Action")="CANCEL") first = rows.%Get("AskBy") }
 set units = ##class(CrunchCo.OrderAdvice).Units(part, "CANCEL"), value = ##class(CrunchCo.OrderAdvice).Value(part, "CANCEL")
 set context.weight.Share = ##class(CrunchCo.Facts).Share(units, 10000), context.weight.DaysLeft = $select(first = "": 14, 1: ##class(CrunchCo.Clock).DaysTo(first))
 set context.analysis.rootCauseAnalysis = ##class(CrunchCo.Facts).Number(units)_" of the "_##class(CrunchCo.Facts).Number(onOrder)_" units on order are not needed."
 set context.analysis.impactAnalysis = "They cost $"_##class(CrunchCo.Facts).Number($fnumber(value, "", 0))_"."
 set status = context.Checked("Checked every open order line against store orders, the plan, late deliveries and shelf life.")
 ]]></code>
<rule name='Severity' rule='CrunchCo.Rule.Severity' resultLocation='context.analysis.severity' ruleContext='context.weight'/>
<rule name='Urgency' rule='CrunchCo.Rule.Urgency' resultLocation='context.analysis.urgency' ruleContext='context.weight'/>
<code name='What to run'><![CDATA[
 set context.start = ##class(CrunchCo.Msg.ScenarioStart).%New(), context.start.templateName = "CCExcess"
 set parameter = ##class(CrunchCo.Msg.ScenarioParameter).%New(), parameter.parameterName = "productId", parameter.value = context.component.uid
 do context.start.contexts.Insert(parameter)
 ]]></code>
<call name='Start the run' target='Scenario Analysis' async='0'>
<request type='CrunchCo.Msg.ScenarioStart'>
<assign name='The run' property='callrequest' value='context.start' action='set'/>
</request>
<response type='CrunchCo.Msg.ScenarioRun'>
<assign name='The run' property='context.run' value='callresponse' action='set'/>
</response>
</call>
<while name='Not finished?' condition='(context.run.status &apos;= "Complete") &amp;&amp; (context.run.status &apos;= "Error") &amp;&amp; (context.looks &lt; 120)'>
<delay name='Wait' duration='"PT5S"'/>
<assign name='Looks' property='context.looks' value='context.looks + 1' action='set'/>
<call name='Read the run' target='Scenario Analysis' async='0'>
<request type='CrunchCo.Msg.ScenarioQuery'>
<assign property='callrequest.RunId' value='context.run.uid' action='set'/>
</request>
<response type='CrunchCo.Msg.ScenarioRun'>
<assign name='The run' property='context.run' value='callresponse' action='set'/>
</response>
</call>
</while>
<code name='One option for each possibility'><![CDATA[
 set key = "", number = 0
 if context.run.status '= "Complete" $$$ThrowStatus($$$ERROR($$$GeneralError, "The Scenario Analysis run ended as "_context.run.status))
 set part = context.component.uid
 set context.answers = "", cancel = $listlength(##class(CrunchCo.OrderAdvice).Lines(part, "CANCEL")), minimum = $listlength(##class(CrunchCo.OrderAdvice).Lines(part, "MINIMUM")), review = $listlength(##class(CrunchCo.OrderAdvice).Lines(part, "REVIEW"))
 for choice = "cancel", "minimum", "review", "none" {
     set key = ""
     for {
         set possibility = context.run.report.GetNext(.key)
         quit:key=""
         if possibility.Parameter() '= choice continue
         set number = number + 1, actions = ##class(CrunchCo.Scenario.Excess).Actions(choice), lines = ##class(CrunchCo.OrderAdvice).Lines(part, actions), units = ##class(CrunchCo.OrderAdvice).Units(part, actions), saved = +possibility.Impact("CCSaved")
         // a run that cancelled nothing cannot say that cancelling is safe
         if (choice '= "none") && 'saved $$$ThrowStatus($$$ERROR($$$GeneralError, "The Scenario Analysis run did not cancel the order lines"))
         set short = +possibility.Impact("CCUnitsShort"), wait = +possibility.Impact("CCBasketsWait"), shipped = 0
         for i = 1:1:$listlength(lines) { set shipped = shipped + (##class(CrunchCo.OrderAdvice).ByLineOpen($list(lines, i)).Reason = "ASK") }
         set gone = [] for i = 1:1:$listlength(lines) { do gone.%Push($list(lines, i)) }
         set effect = ##class(%DynamicObject).%FromJSON(##class(CrunchCo.OrderRules).Effect(part, gone.%ToJSON())), from = effect.from, context.answers = context.answers_$select(number = 1: "", 1: ",")_number
         set data = {"snapshotId":(possibility.snapshotId), "choice":(choice), "units":(units), "orderLines":($listlength(lines)), "saved":(saved), "unitsShort":(short), "basketsWait":(wait), "from":(from)}
         if effect.below set data.warning = "Stock could fall to "_##class(CrunchCo.Facts).Number(effect.least)_" units on "_##class(CrunchCo.Facts).Day(effect.on)_", below its minimum of "_##class(CrunchCo.Facts).Number(effect.minimum)_"."
         set name = $case(choice, "cancel": "Cancel "_$listlength(lines)_" "_$select($listlength(lines) = 1: "line that is", 1: "lines that are")_" not needed, "_##class(CrunchCo.Facts).Number(units)_" units", "minimum": "Also cancel "_minimum_" kept for minimum stock, "_##class(CrunchCo.Facts).Number(units)_" units", "review": "Also cancel "_$select(minimum: "all ", 1: "")_review_" to review, "_##class(CrunchCo.Facts).Number(units)_" units", : "Leave them")
         set does = $case(choice, "none": "No change.", : $select(wait: "In the hardest case tested, "_##class(CrunchCo.Facts).Number(wait)_$select(wait = 1: " basket", 1: " baskets")_" could be late, the first on "_##class(CrunchCo.Facts).Day(from)_".", 1: "No basket is late in any of the 16 cases tested."))
         set downside = $select(choice = "none": "", 1: "The supplier may charge for cancelling."_$select(shipped: " Ask first about "_shipped_" that may have shipped.", 1: ""))
         set status = context.Option(number, name, does, downside, (possibility.snapshotId = context.run.recommendation), data, "")
     }
 }
 set status = context.Checked("Worked out the effect of "_number_" choices (Scenario Analysis).")
 do context.Found("decide", "To decide")
 set status = context.Save(##class(CrunchCo.Facts).Lookup("WhoIsAsked", "Component over"))
 ]]></code>
<call name='Ask' target='@context.role' async='1'>
<request type='EnsLib.Workflow.TaskRequest'>
<assign property='callrequest.%Subject' value='"Over: "_context.name' action='set'/>
<assign property='callrequest.%Message' value='context.analysis.rootCauseAnalysis' action='set'/>
<assign property='callrequest.%Actions' value='context.answers' action='set'/>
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
<if name='Answered?' condition='context.choice ? 1N'>
<true>
<call name='Look again' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='##class(CrunchCo.Clock).Date(process.LookAgainDays)' action='set'/>
<assign property='callrequest.Reason' value='"Open orders of the component"' action='set'/>
</request>
</call>
<code name='Check the lines again'><![CDATA[
 set status = ##class(CrunchCo.OrderRules).Refresh()
 set chosen = context.Chosen(), context.sent = $listlength(##class(CrunchCo.Scenario.Chosen).Still(chosen.snapshotId, context.component.uid, chosen.choice))
 ]]></code>
<call name='Resolve the run with it' target='Scenario Analysis' async='0'>
<request type='CrunchCo.Msg.ScenarioChoice'>
<assign property='callrequest.RunId' value='context.run.uid' action='set'/>
<assign property='callrequest.SnapshotId' value='context.Chosen().snapshotId' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
<code name='Done'><![CDATA[
 set chosen = context.Chosen(), needed = chosen.orderLines - context.sent
 set said = $select(chosen.choice = "none": "Nothing was sent. The orders are unchanged.", context.sent = 0: "Nothing was sent, because the lines may now be needed.", 1: "Cancellation of "_context.sent_$select(context.sent = 1: " line", 1: " lines")_" sent to Ledgerline."_$select(needed: " "_needed_$select(needed = 1: " may now be needed and was", 1: " may now be needed and were")_" not cancelled.", 1: ""))
 set status = context.Done($select(context.sent: "cancelled", 1: "left"), said, ##class(CrunchCo.Clock).Date(process.LookAgainDays))
 ]]></code>
</true>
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
