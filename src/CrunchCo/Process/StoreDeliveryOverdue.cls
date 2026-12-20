/// A shipment to a store that is past its committed arrival by more than the tolerance (KPI CCStoreDeliveryOverdue). The
/// carrier is asked. A person is asked only when the carrier cannot account for it.
Class CrunchCo.Process.StoreDeliveryOverdue Extends Ens.BusinessProcessBPL [ ClassType = persistent, DependsOn = CrunchCo.Process.Context ]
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
<property name='shipment' type='SC.Data.SalesShipment' instantiate='0'/>
<property name='carrier' type='%String' instantiate='0'/>
<property name='asks' type='%String' instantiate='0'/>
<property name='units' type='%Integer' instantiate='0'/>
<property name='says' type='CrunchCo.Msg.CarrierAnswer' instantiate='0'/>
<property name='facts' type='CrunchCo.Rule.ShipmentFacts' instantiate='1'/>
<property name='verdict' type='%String' instantiate='0'/>
<property name='canReplace' type='%Boolean' instantiate='0'/>
</context>
<sequence>
<scope name='Find out and act'>
<code name='Open the analysis'><![CDATA[ set status = context.Open(request) ]]></code>
<assign name='Shipment' property='context.shipment' value='context.getImpactedObject()' action='set'/>
<code name='Read the shipment'><![CDATA[
 set context.name = ##class(CrunchCo.Facts).Value("Customer", context.shipment.customerId, "name")
 set context.carrier = ##class(CrunchCo.Facts).Value("Carrier", context.shipment.carrierId, "name")
 set context.asks = ##class(CrunchCo.Facts).Lookup("CarrierItem", context.shipment.carrierId, "Carrier Tracking "_context.carrier)
 set context.units = ##class(CrunchCo.Facts).UnitsOn("SalesShipment", context.shipment.uid)
 set context.weight.Share = ##class(CrunchCo.Facts).Share(context.units, 10), context.weight.DaysLeft = 0
 set context.analysis.rootCauseAnalysis = context.name_", "_context.units_" baskets, shipped "_##class(CrunchCo.Facts).Day(context.shipment.actualShipDate)_" with "_context.carrier_". No delivery is recorded."
 set context.analysis.impactAnalysis = "Due at the store "_##class(CrunchCo.Facts).Day(context.shipment.committedTimeOfArrival)_"."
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
<switch name='Delivered, on its way, or lost'>
<case name='Delivered' condition='context.verdict = "Delivered"'>
<code name='Found'><![CDATA[ do context.Found("delivered", context.carrier_": delivered "_##class(CrunchCo.Facts).Day(context.says.DeliveredAt)) ]]></code>
<call name='Record the delivery' target='Shipment Records' async='0'>
<request type='CrunchCo.Msg.ShipmentUpdate'>
<assign property='callrequest.Type' value='"SalesShipment"' action='set'/>
<assign property='callrequest.ShipmentId' value='context.shipment.uid' action='set'/>
<assign property='callrequest.Carrier' value='context.carrier' action='set'/>
<assign property='callrequest.Text' value='context.answer' action='set'/>
<assign property='callrequest.ArrivedAt' value='context.says.DeliveredAt' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
<code name='Save'><![CDATA[ set status = context.Checked("Delivery recorded in SCO."), status = context.Save() ]]></code>
</case>
<case name='On its way' condition='context.verdict = "NewDate"'>
<code name='Found'><![CDATA[ do context.Found("newDate", context.carrier_": due "_##class(CrunchCo.Facts).Day(context.says.Estimate), $extract(context.says.Estimate, 1, 10)) ]]></code>
<call name='Look again on that day' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='context.until' action='set'/>
<assign property='callrequest.Reason' value='"New delivery date"' action='set'/>
</request>
</call>
<if name='Is the date new to the store?' condition='$extract(context.shipment.updatedEta, 1, 10) &apos;= context.until'>
<true>
<call name='Tell the store' target='Outgoing Mail' async='1'>
<request type='CrunchCo.Msg.Mail'>
<assign property='callrequest.Recipient' value='context.name' action='set'/>
<assign property='callrequest.Subject' value='"Your delivery from CrunchCo: new date"' action='set'/>
<assign property='callrequest.Text' value='"The delivery of "_context.units_" baskets shipped on "_##class(CrunchCo.Facts).Day(context.shipment.actualShipDate)_" is now due on "_##class(CrunchCo.Facts).Day(context.until)_". Carrier: "_context.carrier_"."' action='set'/>
</request>
</call>
<code name='Told'><![CDATA[ set status = context.Checked("Store told of the new date.") ]]></code>
</true>
</if>
<call name='Record the new date' target='Shipment Records' async='0'>
<request type='CrunchCo.Msg.ShipmentUpdate'>
<assign property='callrequest.Type' value='"SalesShipment"' action='set'/>
<assign property='callrequest.ShipmentId' value='context.shipment.uid' action='set'/>
<assign property='callrequest.Carrier' value='context.carrier' action='set'/>
<assign property='callrequest.Text' value='context.answer' action='set'/>
<assign property='callrequest.Estimate' value='context.says.Estimate' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
<code name='Save'><![CDATA[ set status = context.Save() ]]></code>
</case>
<default name='Lost'>
<code name='Two options'><![CDATA[
 set context.canReplace = ##class(CrunchCo.Facts).CanReplace(context.shipment.uid)
 do context.Found("decide", context.carrier_": "_$select(context.says.LastScanAt = "": "has no record of it", 1: "no scan since "_##class(CrunchCo.Facts).Day(context.says.LastScanAt)))
 set status = context.Checked("The components for a replacement are "_$select(context.canReplace: "", 1: "not all ")_"on hand.")
 set status = context.Option(1, "Send a replacement", "Sends a replacement order for "_context.units_" baskets to Bayline and a claim to "_context.carrier_".", "A second delivery is paid for. If the first arrives, the store has "_context.units_" baskets too many.", context.canReplace, , "The components are on hand, so the store need not wait for a trace.")
 set status = context.Option(2, "Wait and open a trace", "Sends a trace request to "_context.carrier_". IRIS looks again on "_##class(CrunchCo.Facts).Day(##class(CrunchCo.Clock).Date(process.TraceDays))_".", "The store still has to wait. A trace can take "_process.TraceDays_" days.", 'context.canReplace, , "The components for a replacement are not all on hand.")
 set status = context.Save(##class(CrunchCo.Facts).Lookup("WhoIsAsked", "Store delivery overdue"))
 ]]></code>
<call name='Ask' target='@context.role' async='1'>
<request type='EnsLib.Workflow.TaskRequest'>
<assign property='callrequest.%Subject' value='"Lost: "_context.units_" baskets for "_context.name' action='set'/>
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
<case name='Send a replacement' condition='context.choice = 1'>
<call name='Order the replacement' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"Replace"' action='set'/>
<assign property='callrequest.Reference' value='context.shipment.uid' action='set'/>
<assign property='callrequest.Units' value='context.units' action='set'/>
<assign property='callrequest.Text' value='"Replacement for "_context.name' action='set'/>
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
<assign property='callrequest.Type' value='"SalesShipment"' action='set'/>
<assign property='callrequest.ShipmentId' value='context.shipment.uid' action='set'/>
<assign property='callrequest.Carrier' value='context.carrier' action='set'/>
<assign property='callrequest.Text' value='context.answer' action='set'/>
<assign property='callrequest.GivenUp' value='1' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
<code name='Done'><![CDATA[ set status = context.Done("replaced", "Replacement order sent to Bayline. Claim sent to "_context.carrier_".") ]]></code>
</case>
<case name='Wait and open a trace' condition='context.choice = 2'>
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
