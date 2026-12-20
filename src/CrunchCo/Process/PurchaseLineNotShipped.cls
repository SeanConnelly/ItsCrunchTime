/// A purchase order line that has not shipped, past its ship date by more than the tolerance (KPI CCPurchaseLinesLate).
/// The supplier is asked. The buyer is asked when it does not reply in time, when its date makes the component short, or
/// when the supplier is one to telephone.
Class CrunchCo.Process.PurchaseLineNotShipped Extends Ens.BusinessProcessBPL [ ClassType = persistent, DependsOn = CrunchCo.Process.Context ]
{

/// Minutes until an outside system that did not answer is asked again.
Property RetryMinutes As %Integer [ InitialExpression = 5 ];

Parameter SETTINGS = "RetryMinutes:Basic";

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='SC.Core.BP.Message.IssueAnalysisRequest' response='Ens.Response' contextsuperclass='CrunchCo.Process.Context' layout='automatic'>
<context>
<property name='line' type='SC.Data.PurchaseOrderLine' instantiate='0'/>
<property name='supplierId' type='%String' instantiate='0'/>
<property name='component' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='128'/></parameters></property>
<property name='units' type='%Integer' instantiate='0'/>
<property name='shipBy' type='%String' instantiate='0'/>
<property name='newDate' type='%String' instantiate='0'/>
<property name='arrives' type='%String' instantiate='0'/>
<property name='facts' type='CrunchCo.Rule.SupplierAnswerFacts' instantiate='1'/>
<property name='verdict' type='%String' instantiate='0'/>
</context>
<sequence>
<scope name='Find out and act'>
<code name='Open the analysis'><![CDATA[ set status = context.Open(request) ]]></code>
<assign name='Order line' property='context.line' value='context.getImpactedObject()' action='set'/>
<code name='Read the line and what its supplier has said'><![CDATA[
 set line = ##class(CrunchCo.Facts).OrderLine(context.line.uid), contact = ##class(CrunchCo.Facts).Contact(line.supplierId)
 set context.name = line.supplier, context.component = line.name, context.supplierId = line.supplierId, context.units = line.units, context.shipBy = line.shipBy
 set asked = ##class(CrunchCo.Facts).Asked(line.lineId, line.shipBy), facts = context.facts
 set facts.Method = contact.method, facts.Asked = $isobject(asked)
 if facts.Asked {
     set facts.Waiting = asked.waiting, facts.Replied = (asked.repliedAt '= ""), facts.ClosedShort = asked.closedShort, context.newDate = asked.shipDate, context.until = asked.until
     set status = context.Checked("Asked "_##class(CrunchCo.Facts).Day(asked.askedAt)_" "_$extract(asked.askedAt, 12, 16)_". "_$select(facts.Replied: "Replied "_$extract(asked.repliedAt, 12, 16)_".", 1: "No reply."))
 }
 if context.newDate '= "" {
     set context.arrives = ##class(CrunchCo.Facts).ArrivesWhenShipped(line.lineId, context.newDate)
     set facts.BreaksCover = ##class(CrunchCo.Projection).MakesShorter(line.component, {"line":(line.lineId), "date":(context.arrives)})
     set status = context.Checked("Component cover worked out with the new date. "_$select(facts.BreaksCover: "A shortage grows.", 1: "No shortage grows."))
 }
 set context.weight.Share = ##class(CrunchCo.Facts).Share(line.units, 500), context.weight.DaysLeft = 0
 set context.analysis.rootCauseAnalysis = line.units_" "_line.name_" from "_line.supplier_", requested to ship "_##class(CrunchCo.Facts).Day(line.shipBy)_". Not shipped."
 set context.analysis.impactAnalysis = "Ordered to arrive "_##class(CrunchCo.Facts).Day(line.deliverBy)_"."
 ]]></code>
<rule name='Severity' rule='CrunchCo.Rule.Severity' resultLocation='context.analysis.severity' ruleContext='context.weight'/>
<rule name='Urgency' rule='CrunchCo.Rule.Urgency' resultLocation='context.analysis.urgency' ruleContext='context.weight'/>
<rule name='What to do' rule='CrunchCo.Rule.SupplierAnswer' resultLocation='context.verdict' ruleContext='context.facts'/>
<switch name='What to do'>
<case name='Ask the supplier' condition='context.verdict = "Ask"'>
<call name='Ask and wait' target='Await Supplier Reply' async='1'>
<request type='CrunchCo.Msg.SupplierRequest'>
<assign property='callrequest.LineId' value='context.line.uid' action='set'/>
<assign property='callrequest.SupplierId' value='context.supplierId' action='set'/>
<assign property='callrequest.Component' value='context.component' action='set'/>
<assign property='callrequest.Units' value='context.units' action='set'/>
<assign property='callrequest.Ask' value='"ShipDate"' action='set'/>
<assign property='callrequest.ShipBy' value='context.shipBy' action='set'/>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Reason' value='"Reply from the supplier"' action='set'/>
</request>
</call>
<code name='Save'><![CDATA[
 do context.Found("waitingReply", "No reply yet", $extract(##class(CrunchCo.Clock).Now(##class(CrunchCo.Facts).Contact(context.supplierId).hours), 1, 10))
 set status = context.Checked(context.name_" asked for a ship date."), status = context.Save()
 ]]></code>
</case>
<case name='Still waiting' condition='context.verdict = "Wait"'>
<code name='Save'><![CDATA[
 do context.Found("waitingReply", "No reply yet", context.until)
 set status = context.Save()
 ]]></code>
</case>
<case name='The date keeps cover' condition='context.verdict = "Record"'>
<call name='Record the date' target='Order Line Date' async='0'>
<request type='CrunchCo.Msg.OrderLineChange'>
<assign property='callrequest.LineId' value='context.line.uid' action='set'/>
<assign property='callrequest.Kind' value='"Date"' action='set'/>
<assign property='callrequest.ShipDate' value='context.newDate' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
<code name='Save'><![CDATA[
 do context.Found("recorded", "Will ship "_##class(CrunchCo.Facts).Day(context.newDate)), context.Checked("Date recorded in Ledgerline and SCO.")
 set status = context.Save()
 ]]></code>
</case>
<case name='The rest will not come' condition='context.verdict = "CloseShort"'>
<call name='Cancel the rest' target='Order Line Date' async='0'>
<request type='CrunchCo.Msg.OrderLineChange'>
<assign property='callrequest.LineId' value='context.line.uid' action='set'/>
<assign property='callrequest.Kind' value='"Cancel"' action='set'/>
<assign property='callrequest.ShipDate' value='""' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
<code name='Save'><![CDATA[
 do context.Found("cancelled", "The supplier will not ship the rest. Line cancelled.")
 set status = context.Save()
 ]]></code>
</case>
<default name='Ask the buyer'>
<code name='Options'><![CDATA[
 set over = ##class(CrunchCo.OrderAdvice).IsCancel(context.line.uid), phone = ##class(CrunchCo.Facts).Contact(context.supplierId).phone
 set enters = "IRIS writes it to the order line in Ledgerline."
 if context.verdict = "Decide" {
     do context.Found("decide", "Will ship "_##class(CrunchCo.Facts).Day(context.newDate)_", arriving "_##class(CrunchCo.Facts).Day(context.arrives))
     set status = context.Option(1, "Accept "_##class(CrunchCo.Facts).Day(context.newDate), "Writes the new ship date to the order line in Ledgerline.", "The units arrive "_##class(CrunchCo.Facts).Day(context.arrives)_". The component is shorter until then.", 'over, , "If you cancel, the units are no longer on order.")
 } elseif context.verdict = "Telephone" {
     do context.Found("telephone", "Not asked: telephone"), context.Checked(context.name_" takes requests by telephone"_$select(phone = "": "", 1: ": "_phone)_". No request was sent.")
     set status = context.Option(1, "Enter the date from the call", "Call "_context.name_$select(phone = "": "", 1: " on "_phone)_" and enter the ship date given. "_enters, "The supplier may miss the date. IRIS checks the line again on that date.", 'over, {"input":"Ship date given by the supplier"}, context.name_" takes requests by telephone only.")
 } else {
     do context.Found("decide", "No reply in time")
     set status = context.Option(1, "Enter the date from the supplier", context.name_" has not replied. Chase it"_$select(phone = "": "", 1: " on "_phone)_" and enter the ship date given. "_enters, "The supplier may miss the date. IRIS checks the line again on that date.", 'over, {"input":"Ship date given by the supplier"}, "If you cancel, the units are no longer on order.")
 }
 if over set status = context.Option(2, "Cancel the line", "Sends a cancellation of the line to Ledgerline.", "The supplier may charge for cancelling.", 1, , "These units are not needed.")
 if 'over set status = context.Option(2, "Cancel and order elsewhere", "Sends a cancellation of the line to Ledgerline.", "A new order has to be placed by hand. No other supplier has been asked.")
 set status = context.Save(##class(CrunchCo.Facts).Lookup("WhoIsAsked", "Purchase line not shipped"))
 ]]></code>
<call name='Ask' target='@context.role' async='1'>
<request type='EnsLib.Workflow.TaskRequest'>
<assign property='callrequest.%Subject' value='"Not shipped: "_context.units_" "_context.component_" from "_context.name' action='set'/>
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
<case name='A date' condition='context.choice = 1'>
<code name='The date'><![CDATA[ if context.verdict '= "Decide" set context.newDate = context.DateGiven() ]]></code>
<call name='Record the date' target='Order Line Date' async='0'>
<request type='CrunchCo.Msg.OrderLineChange'>
<assign property='callrequest.LineId' value='context.line.uid' action='set'/>
<assign property='callrequest.Kind' value='"Date"' action='set'/>
<assign property='callrequest.ShipDate' value='context.newDate' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
<code name='Done'><![CDATA[ set status = context.Done("recorded", "Will ship "_##class(CrunchCo.Facts).Day(context.newDate)_". Sent to Ledgerline.") ]]></code>
</case>
<case name='Cancel' condition='context.choice = 2'>
<call name='Cancel the line' target='Order Line Date' async='0'>
<request type='CrunchCo.Msg.OrderLineChange'>
<assign property='callrequest.LineId' value='context.line.uid' action='set'/>
<assign property='callrequest.Kind' value='"Cancel"' action='set'/>
<assign property='callrequest.ShipDate' value='""' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
<code name='Done'><![CDATA[ set status = context.Done("cancelled", "Cancellation sent to Ledgerline.") ]]></code>
</case>
<default name='Withdrawn'>
<trace name='Withdrawn' value='"The issue closed or was put aside before anyone answered"'/>
</default>
</switch>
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
