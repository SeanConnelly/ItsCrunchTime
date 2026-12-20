/// A humid spell at the warehouse (KPI CCHumidity). The warehouse manager decides, before it starts, whether the handling
/// instruction is sent.
Class CrunchCo.Process.Humidity Extends Ens.BusinessProcessBPL [ ClassType = persistent, DependsOn = CrunchCo.Process.Context ]
{

/// Minutes until an outside system that did not answer is asked again.
Property RetryMinutes As %Integer [ InitialExpression = 5 ];

Parameter SETTINGS = "RetryMinutes:Basic";

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='SC.Core.BP.Message.IssueAnalysisRequest' response='Ens.Response' contextsuperclass='CrunchCo.Process.Context' layout='automatic'>
<context>
<property name='spell' type='SC.Data.SCException' instantiate='0'/>
<property name='days' type='%DynamicObject' instantiate='0'/>
<property name='from' type='%String' instantiate='0'/>
<property name='to' type='%String' instantiate='0'/>
<property name='facts' type='CrunchCo.Rule.HumidityFacts' instantiate='1'/>
<property name='verdict' type='%String' instantiate='0'/>
<property name='goods' type='%String' instantiate='0'/>
</context>
<sequence>
<scope name='Find out and act'>
<code name='Open the analysis'><![CDATA[ set status = context.Open(request) ]]></code>
<assign name='Spell' property='context.spell' value='context.getImpactedObject()' action='set'/>
<code name='The spell and what it exposes'><![CDATA[
 set spell = ##class(%DynamicObject).%FromJSON(context.spell.actionDetails), exposed = ##class(CrunchCo.Spells).Exposed(spell.from, spell.to)
 set context.name = ##class(CrunchCo.Facts).Value("Location", context.spell.associatedObjectId, "name"), context.from = spell.from, context.to = spell.to
 set context.facts.DaysAbove = spell.days, context.facts.Peak = spell.peak, context.facts.Exposed = exposed.onHand + exposed.inbound
 set text = "", categories = exposed.categories.%GetIterator()
 while categories.%GetNext(, .c) { set text = text_$select(text = "": "", 1: " and ")_##class(CrunchCo.Facts).Number(c.units)_" units of "_$zconvert(c.category, "L") }
 set context.weight.Share = 1, context.weight.DaysLeft = ##class(CrunchCo.Clock).DaysTo(spell.from)
 set context.analysis.rootCauseAnalysis = context.spell.reason
 set context.analysis.impactAnalysis = text_" are on hand. "_##class(CrunchCo.Facts).Number(exposed.inbound)_" more are due in those days."
 set status = context.Checked("Forecast and dock readings read."), status = context.Checked("Stock on hand and inbound due on those days counted.")
 set context.goods = "", categories = exposed.categories.%GetIterator()
 while categories.%GetNext(, .c) { set context.goods = context.goods_$select(context.goods = "": "", 1: " and ")_$zconvert(c.category, "L") }
 ]]></code>
<rule name='Severity' rule='CrunchCo.Rule.Severity' resultLocation='context.analysis.severity' ruleContext='context.weight'/>
<rule name='Urgency' rule='CrunchCo.Rule.Urgency' resultLocation='context.analysis.urgency' ruleContext='context.weight'/>
<rule name='What to recommend' rule='CrunchCo.Rule.HumidityAction' resultLocation='context.verdict' ruleContext='context.facts'/>
<code name='Two options'><![CDATA[
 do context.Found("decide", "Peak "_context.facts.Peak_"%")
 set status = context.Option(1, "Send the handling instruction", "Tells Bayline to put inbound "_context.goods_" away on arrival and to cover goods stored near the doors.", "Receiving takes longer on those days.", (context.verdict = "Send"), , "Humidity is forecast above the limit on "_context.facts.DaysAbove_$select(context.facts.DaysAbove = 1: " day.", 1: " days."))
 set status = context.Option(2, "Take no action", "Nothing is sent.", $zconvert($extract(context.goods), "U")_$extract(context.goods, 2, *)_" at the dock take on moisture for "_context.facts.DaysAbove_$select(context.facts.DaysAbove = 1: " day.", 1: " days."), (context.verdict '= "Send"), , "Humidity stays under the limit.")
 set status = context.Save(##class(CrunchCo.Facts).Lookup("WhoIsAsked", "Humidity"))
 ]]></code>
<call name='Ask' target='@context.role' async='1'>
<request type='EnsLib.Workflow.TaskRequest'>
<assign property='callrequest.%Subject' value='"Humidity: "_context.name' action='set'/>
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
<if name='Answered?' condition='context.choice ? 1N'>
<true>
<call name='Look again after the spell' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='$zdate($zdateh(context.to, 3) + 1, 3)' action='set'/>
<assign property='callrequest.Reason' value='"End of the humid spell"' action='set'/>
</request>
</call>
<if name='Send it?' condition='context.choice = 1'>
<true>
<call name='Send the instruction' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"Handling"' action='set'/>
<assign property='callrequest.Reference' value='context.spell.associatedObjectId' action='set'/>
<assign property='callrequest.Units' value='context.facts.Exposed' action='set'/>
<assign property='callrequest.Text' value='"From "_##class(CrunchCo.Facts).Day(context.from)_" to "_##class(CrunchCo.Facts).Day(context.to)_": put inbound cookies and candy away on arrival. Cover goods stored near the doors."' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
</true>
</if>
<code name='Done'><![CDATA[ set status = context.Done($select(context.choice = 1: "sent", 1: "none"), $select(context.choice = 1: "Handling instruction sent to Bayline.", 1: "Nothing was sent."), $zdate($zdateh(context.to, 3) + 1, 3)) ]]></code>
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
