/// A supplier's shipment that is past its expected arrival by more than the tolerance (KPI CCInboundLate). The carrier is
/// asked. The receiving lead is asked when it says it has delivered; the buyer when it cannot account for the shipment, or
/// when its new date makes a component short.
Class CrunchCo.Process.InboundNotReceived Extends Ens.BusinessProcessBPL [ ClassType = persistent, DependsOn = CrunchCo.Process.Context ]
{

/// Days a carrier has to trace a shipment.
Property TraceDays As %Integer [ InitialExpression = 5 ];

/// Minutes until an outside system that did not answer is asked again.
Property RetryMinutes As %Integer [ InitialExpression = 5 ];

Parameter SETTINGS = "TraceDays:Basic,RetryMinutes:Basic";

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='SC.Core.BP.Message.IssueAnalysisRequest' response='Ens.Response' contextsuperclass='CrunchCo.Process.Context' layout='automatic'>
<context>
<property name='shipment' type='SC.Data.SupplyShipment' instantiate='0'/>
<property name='carrier' type='%String' instantiate='0'/>
<property name='asks' type='%String' instantiate='0'/>
<property name='units' type='%Integer' instantiate='0'/>
<property name='says' type='CrunchCo.Msg.CarrierAnswer' instantiate='0'/>
<property name='facts' type='CrunchCo.Rule.ShipmentFacts' instantiate='1'/>
<property name='verdict' type='%String' instantiate='0'/>
<property name='components' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='512'/></parameters></property>
<property name='breaks' type='%Boolean' instantiate='0'/>
</context>
<sequence>
<scope name='Find out and act'>
<code name='Open the analysis'><![CDATA[ set status = context.Open(request) ]]></code>
<assign name='Shipment' property='context.shipment' value='context.getImpactedObject()' action='set'/>
<code name='Read the shipment'><![CDATA[
 set context.name = ##class(CrunchCo.Facts).Value("Supplier", context.shipment.supplierId, "name")
 set context.components = ##class(CrunchCo.Facts).Names(##class(CrunchCo.Facts).ComponentsOn(context.shipment.uid))
 set context.carrier = ##class(CrunchCo.Facts).Value("Carrier", context.shipment.carrierId, "name")
 set context.asks = ##class(CrunchCo.Facts).Lookup("CarrierItem", context.shipment.carrierId, "Carrier Tracking "_context.carrier)
 set context.units = ##class(CrunchCo.Facts).UnitsOn("SupplyShipment", context.shipment.uid)
 set context.weight.Share = ##class(CrunchCo.Facts).Share(context.units, 1500), context.weight.DaysLeft = 2
 set context.analysis.rootCauseAnalysis = context.units_" units from "_context.name_" ("_context.components_"), expected "_##class(CrunchCo.Facts).Day(context.shipment.estimatedTimeOfArrival)_" with "_context.carrier_". Not scanned in."
 ]]></code>
<rule name='Severity' rule='CrunchCo.Rule.Severity' resultLocation='context.analysis.severity' ruleContext='context.weight'/>
<rule name='Urgency' rule='CrunchCo.Rule.Urgency' resultLocation='context.analysis.urgency' ruleContext='context.weight'/>
<call name='Ask the carrier' target='@context.asks' async='0'>
<request type='CrunchCo.Msg.ShipmentQuery'>
<assign property='callrequest.Reference' value='context.shipment.uid' action='set'/>
</request>
<response type='CrunchCo.Msg.CarrierAnswer'>
<assign name='The answer' property='context.says' value='callresponse' action='set'/>
</response>
</call>
<code name='What it said'><![CDATA[
 set facts = context.facts, says = context.says
 set facts.Status = says.Status, facts.HasDeliveryTime = (says.DeliveredAt '= ""), facts.NoScanLimit = ##class(CrunchCo.Settings).Get("NoScanDays")
 set facts.DaysToEstimate = $select(says.Estimate = "": -1, 1: ##class(CrunchCo.Clock).DaysTo(says.Estimate))
 set facts.DaysWithoutScan = $select(says.LastScanAt = "": 99, 1: -##class(CrunchCo.Clock).DaysTo(says.LastScanAt))
 set status = context.Checked(context.carrier_" asked. "_$select(facts.HasDeliveryTime: "Delivered "_##class(CrunchCo.Facts).Day(says.DeliveredAt)_".", says.LastScanAt = "": "It has no record.", 1: "Last scan "_##class(CrunchCo.Facts).Day(says.LastScanAt)_", "_says.LastScanPlace_"."))
 ]]></code>
<rule name='What it means' rule='CrunchCo.Rule.ShipmentVerdict' resultLocation='context.verdict' ruleContext='context.facts'/>
<if name='On its way: does the new date make a component short?' condition='context.verdict = "NewDate"'>
<true>
<code name='Cover with the new date'><![CDATA[
 set context.breaks = ##class(CrunchCo.Facts).BreaksCover(context.shipment.uid, context.says.Estimate)
 set status = context.Checked("Component cover worked out with the new date. "_$select(context.breaks: "A shortage grows.", 1: "No shortage grows."))
 ]]></code>
<call name='Record the new date' target='Shipment Records' async='0'>
<request type='CrunchCo.Msg.ShipmentUpdate'>
<assign property='callrequest.Type' value='"SupplyShipment"' action='set'/>
<assign property='callrequest.ShipmentId' value='context.shipment.uid' action='set'/>
<assign property='callrequest.Carrier' value='context.carrier' action='set'/>
<assign property='callrequest.Text' value='context.answer' action='set'/>
<assign property='callrequest.Estimate' value='context.says.Estimate' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
</true>
</if>
<assign name='What it means' property='context.analysis.impactAnalysis' value='$select(context.verdict &apos;= "NewDate": "Until this is settled, stock projections count the units as arriving tomorrow.", context.breaks: "A component is shorter with the new date.", 1: "Stock still covers the orders with the new date.")' action='set'/>
<switch name='What is to be done'>
<case name='On its way, cover holds' condition='(context.verdict = "NewDate") &amp;&amp; &apos;context.breaks'>
<code name='Found'><![CDATA[ do context.Found("newDate", context.carrier_": arrives "_##class(CrunchCo.Facts).Day(context.says.Estimate), $extract(context.says.Estimate, 1, 10)) ]]></code>
<call name='Look again on that day' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='context.until' action='set'/>
<assign property='callrequest.Reason' value='"New delivery date"' action='set'/>
</request>
</call>
<code name='Save'><![CDATA[ set status = context.Save() ]]></code>
</case>
<case name='Delivered, not scanned in' condition='context.verdict = "Delivered"'>
<code name='Two options'><![CDATA[
 do context.Found("withReceiving", context.carrier_": delivered "_##class(CrunchCo.Facts).Day(context.says.DeliveredAt)_", not scanned in")
 set status = context.Option(1, "Found, book it in", "Tells Bayline to book in "_##class(CrunchCo.Facts).Number(context.units)_" units. They count as stock after Bayline's next update.", "If fewer are found, the count has to be corrected in Bayline.", 1, , context.carrier_" recorded the delivery on "_##class(CrunchCo.Facts).Day(context.says.DeliveredAt)_".")
 set status = context.Option(2, "Not found", "Sends a trace request to "_context.carrier_", quoting its delivery record.", "The units stay unaccounted for. A trace can take "_process.TraceDays_" days.")
 set status = context.Save(##class(CrunchCo.Facts).Lookup("WhoIsAsked", "Inbound delivered, not scanned in"))
 ]]></code>
<call name='Ask' target='@context.role' async='1'>
<request type='EnsLib.Workflow.TaskRequest'>
<assign property='callrequest.%Subject' value='"Delivered, not scanned in: "_context.units_" units from "_context.name' action='set'/>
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
<while name='SCO has not noted the answer yet?' condition='(context.choice &gt; 0) &amp;&amp; (context.Noted() = 0) &amp;&amp; (context.waits &lt; 20)'>
<delay name='Give it a moment' duration='"PT1S"'/>
<assign name='Waits' property='context.waits' value='context.waits + 1' action='set'/>
</while>
</case>
<default name='Lost, or the new date makes a component short'>
<code name='Two options'><![CDATA[
 do context.Found("decide", context.carrier_": "_$select(context.breaks: "arrives "_##class(CrunchCo.Facts).Day(context.says.Estimate), 1: $select(context.says.LastScanAt = "": "has no record of it", 1: "no scan since "_##class(CrunchCo.Facts).Day(context.says.LastScanAt))))
 set status = context.Option(1, "Order the units again", "Sends an order for the same "_##class(CrunchCo.Facts).Number(context.units)_" units to Ledgerline and a claim to "_context.carrier_".", "A second delivery is paid for. If the first arrives, "_context.units_" units are over.")
 if context.breaks set status = context.Option(2, "Wait for the new date", "Nothing is sent. IRIS looks again on "_##class(CrunchCo.Facts).Day(context.says.Estimate)_".", "The component is short until then.", 1)
 if 'context.breaks set status = context.Option(2, "Wait and open a trace", "Sends a trace request to "_context.carrier_". IRIS looks again on "_##class(CrunchCo.Facts).Day(##class(CrunchCo.Clock).Date(process.TraceDays))_".", "The units stay unaccounted for. A trace can take "_process.TraceDays_" days.", 1, , "No component runs short while it is traced.")
 set status = context.Save(##class(CrunchCo.Facts).Lookup("WhoIsAsked", "Inbound not received"))
 ]]></code>
<call name='Ask' target='@context.role' async='1'>
<request type='EnsLib.Workflow.TaskRequest'>
<assign property='callrequest.%Subject' value='"Inbound not received: "_context.units_" units from "_context.name' action='set'/>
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
<while name='SCO has not noted the answer yet?' condition='(context.choice &gt; 0) &amp;&amp; (context.Noted() = 0) &amp;&amp; (context.waits &lt; 20)'>
<delay name='Give it a moment' duration='"PT1S"'/>
<assign name='Waits' property='context.waits' value='context.waits + 1' action='set'/>
</while>
</default>
</switch>
<switch name='Answer'>
<case name='Book it in' condition='(context.outcome = "withReceiving") &amp;&amp; (context.choice = 1)'>
<call name='Book it in' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"BookIn"' action='set'/>
<assign property='callrequest.Reference' value='context.shipment.uid' action='set'/>
<assign property='callrequest.Units' value='context.units' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Look again tomorrow' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='##class(CrunchCo.Clock).Date(1)' action='set'/>
<assign property='callrequest.Reason' value='"Booking in by Bayline"' action='set'/>
</request>
</call>
<code name='Done'><![CDATA[ set status = context.Done("bookedIn", "Bayline told to book it in.", ##class(CrunchCo.Clock).Date(1)) ]]></code>
</case>
<case name='Order again' condition='context.choice = 1'>
<call name='Order the units again' target='Purchasing System' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"Reorder"' action='set'/>
<assign property='callrequest.Reference' value='context.shipment.uid' action='set'/>
<assign property='callrequest.Units' value='context.units' action='set'/>
<assign property='callrequest.Text' value='context.components' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Claim from the carrier' target='@context.asks' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"Claim"' action='set'/>
<assign property='callrequest.Reference' value='context.shipment.uid' action='set'/>
<assign property='callrequest.Units' value='context.units' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Give the first one up' target='Shipment Records' async='0'>
<request type='CrunchCo.Msg.ShipmentUpdate'>
<assign property='callrequest.Type' value='"SupplyShipment"' action='set'/>
<assign property='callrequest.ShipmentId' value='context.shipment.uid' action='set'/>
<assign property='callrequest.Carrier' value='context.carrier' action='set'/>
<assign property='callrequest.Text' value='context.answer' action='set'/>
<assign property='callrequest.GivenUp' value='1' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
<code name='Done'><![CDATA[ set status = context.Done("reordered", "Order sent to Ledgerline. Claim sent to "_context.carrier_".") ]]></code>
</case>
<case name='Wait for the new date' condition='(context.choice = 2) &amp;&amp; context.breaks'>
<call name='Look again on that day' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='$extract(context.says.Estimate, 1, 10)' action='set'/>
<assign property='callrequest.Reason' value='"New delivery date"' action='set'/>
</request>
</call>
<code name='Done'><![CDATA[ set status = context.Done("newDate", context.carrier_": arrives "_##class(CrunchCo.Facts).Day(context.says.Estimate), $extract(context.says.Estimate, 1, 10)) ]]></code>
</case>
<case name='Trace' condition='context.choice = 2'>
<call name='Ask for a trace' target='@context.asks' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"Trace"' action='set'/>
<assign property='callrequest.Reference' value='context.shipment.uid' action='set'/>
<assign property='callrequest.Units' value='context.units' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<call name='Look again after the trace' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='##class(CrunchCo.Clock).Date(process.TraceDays)' action='set'/>
<assign property='callrequest.Reason' value='"Trace with the carrier"' action='set'/>
</request>
</call>
<code name='Done'><![CDATA[ set status = context.Done("traced", "Trace request sent to "_context.carrier_".", ##class(CrunchCo.Clock).Date(process.TraceDays)) ]]></code>
</case>
<default name='Nothing more'>
<trace name='Nothing more' value='"Nobody was asked, or the task was withdrawn"'/>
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
