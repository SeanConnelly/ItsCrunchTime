/// A component whose stock and deliveries do not cover store orders or the plan (KPI CCComponentShort). Every late shipment of
/// it is asked about first. Scenario Analysis then works out which open order line can be brought forward, and what each
/// would leave short. When no order and no delivery covers it, the component can be kept for the baskets that earn most for
/// each unit of it. The warehouse manager chooses; with nothing to choose from, nobody is asked.
Class CrunchCo.Process.ComponentShort Extends Ens.BusinessProcessBPL [ ClassType = persistent, DependsOn = CrunchCo.Process.Context ]
{

/// Minutes until an outside system that did not answer is asked again.
Property RetryMinutes As %Integer [ InitialExpression = 5 ];

Parameter SETTINGS = "RetryMinutes:Basic";

XData BPL [ XMLNamespace = "http://www.intersystems.com/bpl" ]
{
<process language='objectscript' request='SC.Core.BP.Message.IssueAnalysisRequest' response='Ens.Response' contextsuperclass='CrunchCo.Process.Context' layout='automatic'>
<context>
<property name='component' type='SC.Data.Product' instantiate='0'/>
<property name='start' type='CrunchCo.Msg.ScenarioStart' instantiate='0'/>
<property name='run' type='CrunchCo.Msg.ScenarioRun' instantiate='0'/>
<property name='looks' type='%Integer' initialexpression='0' instantiate='0'/>
<property name='shipment' type='SC.Data.SupplyShipment' instantiate='0'/>
<property name='carrier' type='%String' instantiate='0'/>
<property name='asks' type='%String' instantiate='0'/>
<property name='units' type='%Integer' instantiate='0'/>
<property name='says' type='CrunchCo.Msg.CarrierAnswer' instantiate='0'/>
<property name='facts' type='CrunchCo.Rule.ShipmentFacts' instantiate='1'/>
<property name='verdict' type='%String' instantiate='0'/>
<property name='onHand' type='%Integer' instantiate='0'/>
<property name='late' type='%ListOfDataTypes' instantiate='0'/>
<property name='key' type='%String' instantiate='0'><parameters><parameter name='MAXLEN' value='64'/></parameters></property>
<property name='needBy' type='%String' instantiate='0'/>
<property name='short' type='%Integer' instantiate='0'/>
<property name='coveredOn' type='%String' instantiate='0'/>
<property name='who' type='%String' instantiate='0'>
<parameters>
<parameter name='MAXLEN'  value='200' />
</parameters>
</property>
<property name='choices' type='%Integer' instantiate='0'/>
<property name='unitsShort' type='%Integer' instantiate='0'/>
<property name='best' type='%Integer' instantiate='0'/>
</context>
<sequence>
<scope name='Find out and act'>
<code name='Open the analysis'><![CDATA[ set status = context.Open(request) ]]></code>
<assign name='Component' property='context.component' value='context.getImpactedObject()' action='set'/>
<code name='Component'><![CDATA[  set context.name = context.component.name, context.late = ##class(CrunchCo.Facts).LateFor(context.component.uid) ]]></code>
<call name='Ask the warehouse system for the count' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.StockQuery'>
<assign property='callrequest.ComponentId' value='context.component.uid' action='set'/>
</request>
<response type='CrunchCo.Msg.StockCount'>
<assign name='Onhand' property='context.onHand' value='callresponse.Units' action='set'/>
</response>
</call>
<code name='Checked'><![CDATA[ set status = context.Checked("Count read from Bayline: "_##class(CrunchCo.Facts).Number(context.onHand)_" units can ship.") ]]></code>
<foreach name='Each late shipment of it' property='context.late' key='context.key'>
<scope name='One carrier may not answer'>
<code name='Shipment'><![CDATA[
 set context.shipment = ##class(SC.Data.SupplyShipment).uidIndexOpen(context.late.GetAt(context.key), , .status)
 set context.carrier = ##class(CrunchCo.Facts).Value("Carrier", context.shipment.carrierId, "name")
 set context.asks = ##class(CrunchCo.Facts).Lookup("CarrierItem", context.shipment.carrierId, "Carrier Tracking "_context.carrier)
 set context.who = ##class(CrunchCo.Facts).Value("Supplier", context.shipment.supplierId, "name")_" shipment"
 ]]></code>
<call name='Ask the carrier' target='@context.asks' async='0'>
<request type='CrunchCo.Msg.ShipmentQuery'>
<assign property='callrequest.Reference' value='context.shipment.uid' action='set'/>
</request>
<response type='CrunchCo.Msg.CarrierAnswer'>
<assign name='The answer' property='context.says' value='callresponse' action='set'/>
</response>
</call>
<if name='A new date?' condition='(context.says.Status = "InTransit") &amp;&amp; (context.says.Estimate &apos;= "")'>
<true>
<code name='Found'><![CDATA[ set context.answer = context.carrier_": arrives "_##class(CrunchCo.Facts).Day(context.says.Estimate), status = context.Checked(context.carrier_": "_context.who_" with "_##class(CrunchCo.Facts).Number(##class(CrunchCo.Facts).UnitsOn("SupplyShipment", context.shipment.uid, context.component.uid))_" units arrives "_##class(CrunchCo.Facts).Day(context.says.Estimate)_".") ]]></code>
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
<false>
<code name='No new date'><![CDATA[ set status = context.Checked(context.carrier_": no new date for the "_context.who_" with "_##class(CrunchCo.Facts).Number(##class(CrunchCo.Facts).UnitsOn("SupplyShipment", context.shipment.uid, context.component.uid))_" units.") ]]></code>
</false>
</if>
<faulthandlers>
<catchall name='No answer'>
<code name='Say so'><![CDATA[ set status = context.Checked(context.carrier_" did not answer about the "_context.who_".") ]]></code>
</catchall>
</faulthandlers>
</scope>
</foreach>
<code name='Cover with the new dates'><![CDATA[
 set run = ##class(CrunchCo.Projection).Run(context.component.uid, ##class(CrunchCo.Settings).Get("ShortageWindowDays")), context.short = run.basketsShort
 set context.needBy = $select(run.firstShort = ##class(CrunchCo.Clock).Date(): ##class(CrunchCo.Clock).Date(1), 1: run.firstShort), context.coveredOn = ##class(CrunchCo.Projection).CoveredOn(run), context.unitsShort = run.short, context.best = run.basketsShort
 set context.weight.Share = 1, context.weight.DaysLeft = $select(run.firstShort = "": 14, 1: ##class(CrunchCo.Clock).DaysTo(run.firstShort))
 set context.analysis.rootCauseAnalysis = $select(run.basis = "orders": "Store orders due "_##class(CrunchCo.Facts).Day(run.firstShort)_" need "_##class(CrunchCo.Facts).Number(run.short)_" units more than the "_##class(CrunchCo.Facts).Number(run.canShip)_" that can ship.", 1: "The plan to "_##class(CrunchCo.Facts).Day(run.lowestDate)_" needs "_##class(CrunchCo.Facts).Number(run.short)_" units more than stock and deliveries give.")
 set context.analysis.impactAnalysis = run.basketsShort_$select(run.basis = "orders": " baskets cannot be packed on time.", 1: " planned baskets cannot be made by "_##class(CrunchCo.Facts).Day(run.lowestDate)_".")
 ]]></code>
<rule name='Severity' rule='CrunchCo.Rule.Severity' resultLocation='context.analysis.severity' ruleContext='context.weight'/>
<rule name='Urgency' rule='CrunchCo.Rule.Urgency' resultLocation='context.analysis.urgency' ruleContext='context.weight'/>
<if name='Still short?' condition='context.short &gt; 0'>
<true>
<code name='What to run'><![CDATA[
 set context.start = ##class(CrunchCo.Msg.ScenarioStart).%New(), context.start.templateName = "CCShortage"
 for input = $listbuild("productId", context.component.uid), $listbuild("needBy", context.needBy) {
     set parameter = ##class(CrunchCo.Msg.ScenarioParameter).%New(), parameter.parameterName = $list(input, 1), parameter.value = $list(input, 2)
     do context.start.contexts.Insert(parameter)
 }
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
<code name='The possibilities that help, best first'><![CDATA[
 kill ranked
 set key = "", context.choices = 0
 if context.run.status '= "Complete" $$$ThrowStatus($$$ERROR($$$GeneralError, "The Scenario Analysis run ended as "_context.run.status))
 for {
     set possibility = context.run.report.GetNext(.key)
     quit:key=""
     set after = possibility.Impact("CCBasketsShort")
     if after < context.best set context.best = after
     if after < context.short set ranked(after, -possibility.Impact("CCReserve"), possibility.Impact("CCDaysSooner"), key) = possibility
 }
 set after = ""
 for {
     set after = $order(ranked(after))
     quit:after=""
     set reserve = ""
     for {
         set reserve = $order(ranked(after, reserve))
         quit:reserve=""
         set sooner = ""
         for {
             set sooner = $order(ranked(after, reserve, sooner))
             quit:sooner=""
             set key = ""
             for {
                 set key = $order(ranked(after, reserve, sooner, key), 1, possibility)
                 quit:(key="")||(context.choices=3)
                 set context.choices = context.choices + 1, line = ##class(CrunchCo.Facts).OrderLine(possibility.Parameter()), shipBy = ##class(CrunchCo.Scenario.Shortage).ShipBy(line.lineId, context.needBy)
                 set status = context.Option(context.choices, "Bring forward "_##class(CrunchCo.Facts).Number(line.units)_" units, "_line.supplier, "Asks "_line.supplier_" to ship by "_##class(CrunchCo.Facts).Day(shipBy)_" instead of "_##class(CrunchCo.Facts).Day(line.shipBy)_", to arrive by "_##class(CrunchCo.Facts).Day(context.needBy)_" instead of "_##class(CrunchCo.Facts).Day(line.deliverBy)_".", $select(after: after_" baskets stay short. ", 1: "")_"The supplier has to agree, and may charge for shipping early.", (possibility.snapshotId = context.run.recommendation), {"snapshotId":(possibility.snapshotId), "shortAfter":(after), "reserve":(-reserve), "lineId":(line.lineId), "supplier":(line.supplier), "shipBy":(shipBy)}, $select(after: "It leaves the fewest baskets short.", $order(ranked(after, reserve, ""), -1) = sooner: "It covers the shortage and leaves the most stock to spare.", 1: "It covers the shortage and moves the ship date the fewest days."))
             }
         }
     }
 }
 set status = context.Checked("Tried bringing forward each of "_context.run.report.Count()_" open "_$select(context.run.report.Count() = 1: "order", 1: "orders")_" (Scenario Analysis). "_$select(context.choices: context.choices_$select(context.choices = 1: " reduces", 1: " reduce")_" the shortage.", 1: "None reduces it in time."))
 ]]></code>
<if name='Nothing covers it?' condition='(context.best &gt; 0) &amp;&amp; (context.coveredOn = "")'>
<true>
<code name='Who waits if it is kept'><![CDATA[
 set kept = ##class(%DynamicObject).%FromJSON(##class(CrunchCo.OrderRules).Reserve(context.component.uid, context.unitsShort, ##class(CrunchCo.Settings).Get("ShortageWindowDays") - 1)), last = ##class(CrunchCo.Clock).Date(##class(CrunchCo.Settings).Get("ShortageWindowDays") - 1)
 // a choice only when some baskets can be put before others, and that is enough
 if kept.keep.%Size() && kept.baskets && 'kept.left {
     set names = "", iterator = kept.keep.%GetIterator() while iterator.%GetNext(, .basket) { set names = names_$listbuild(##class(CrunchCo.Facts).Name(basket)) }
     set waits = "", iterator = kept.wait.%GetIterator() while iterator.%GetNext(.basket, .number) { set waits = waits_$listbuild(##class(CrunchCo.Facts).Number(number)_" "_##class(CrunchCo.Facts).Name(basket)) }
     set context.choices = context.choices + 1, alone = (context.choices = 1)
     set status = context.Option(context.choices, "Keep them for the baskets that earn most", "Tells Bayline to keep them for "_$listtostring(names, ", ")_" until "_##class(CrunchCo.Facts).Day(last)_". Store orders already placed go first.", "Baskets that wait: "_$listtostring(waits, ", ")_".", alone, {"choice":"keep", "shortAfter":(kept.baskets), "baskets":($listtostring(names, ", ")), "until":(last)}, "These baskets earn the most for each unit.")
     if alone set context.choices = 2, status = context.Option(2, "Leave it", "Baskets are packed in the order they are wanted.", "", 0, {"choice":"leave", "shortAfter":(context.short)})
     set status = context.Checked("No order or delivery covers it. Compared the baskets by what they earn for each unit of it.")
 }
 ]]></code>
</true>
</if>
</true>
</if>
<if name='Something to choose from?' condition='context.choices &gt; 0'>
<true>
<code name='Save as a question'><![CDATA[
 do context.Found("decide", context.short_" baskets short")
 set status = context.Save(##class(CrunchCo.Facts).Lookup("WhoIsAsked", "Component short"))
 ]]></code>
<call name='Ask' target='@context.role' async='1'>
<request type='EnsLib.Workflow.TaskRequest'>
<assign property='callrequest.%Subject' value='"Shortage: "_context.name' action='set'/>
<assign property='callrequest.%Message' value='context.analysis.rootCauseAnalysis' action='set'/>
<assign property='callrequest.%Actions' value='$piece("1|1,2|1,2,3|1,2,3,4", "|", context.choices)' action='set'/>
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
<call name='Look again tomorrow at the latest' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='##class(CrunchCo.Clock).Date(1)' action='set'/>
<assign property='callrequest.Reason' value='"The shortage"' action='set'/>
</request>
</call>
<if name='Bring an order forward?' condition='context.Chosen().snapshotId &apos;= ""'>
<true>
<call name='Resolve the run with it' target='Scenario Analysis' async='0'>
<request type='CrunchCo.Msg.ScenarioChoice'>
<assign property='callrequest.RunId' value='context.run.uid' action='set'/>
<assign property='callrequest.SnapshotId' value='context.Chosen().snapshotId' action='set'/>
</request>
<response type='Ens.Response'/>
</call>
<code name='Asked the supplier'><![CDATA[ set status = context.Done("supplierWait", "Request sent to "_context.Chosen().supplier_".", ##class(CrunchCo.Clock).Date(1)) ]]></code>
</true>
<false>
<if name='Keep them?' condition='context.Chosen().choice = "keep"'>
<true>
<call name='Keep them for these baskets' target='Warehouse System' async='0'>
<request type='CrunchCo.Msg.Instruction'>
<assign property='callrequest.Kind' value='"Reserve"' action='set'/>
<assign property='callrequest.Reference' value='context.component.uid' action='set'/>
<assign property='callrequest.Text' value='"Keep for "_context.Chosen().baskets_" until "_context.Chosen().until_". Store orders already placed go first."' action='set'/>
</request>
<response type='CrunchCo.Msg.Receipt'/>
</call>
<code name='Kept'><![CDATA[ set status = context.Done("reserved", "Bayline told to keep them for "_context.Chosen().baskets_".", ##class(CrunchCo.Clock).Date(1)) ]]></code>
</true>
<false>
<code name='Left'><![CDATA[ set status = context.Done("left", "Nothing was sent. Baskets are packed in the order they are wanted.", ##class(CrunchCo.Clock).Date(1)) ]]></code>
</false>
</if>
</false>
</if>
</true>
</if>
</true>
<false>
<call name='Look again' target='Recheck Later' async='1'>
<request type='CrunchCo.Msg.Recheck'>
<assign property='callrequest.IssueUid' value='request.issueId' action='set'/>
<assign property='callrequest.ProcessName' value='request.targetProcess' action='set'/>
<assign property='callrequest.Until' value='$select(context.coveredOn = "": ##class(CrunchCo.Clock).Date(1), 1: context.coveredOn)' action='set'/>
<assign property='callrequest.Reason' value='"The next delivery"' action='set'/>
</request>
</call>
<code name='Save'><![CDATA[
 do context.Found("covered", $select(context.coveredOn = "": "No open order can be brought forward in time", 1: "Deliveries cover it from "_##class(CrunchCo.Facts).Day(context.coveredOn)), $select(context.coveredOn = "": ##class(CrunchCo.Clock).Date(1), 1: context.coveredOn))
 set status = context.Save()
 ]]></code>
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
