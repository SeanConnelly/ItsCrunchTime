/// The whole solution as one production: SCO's own seven items and ours. Setup makes it the running production.
/// <p>Values that belong to no single item are in System Default Settings (<class>CrunchCo.Settings</class>).</p>
Class CrunchCo.Production Extends Ens.Production
{

/// The folders the file adapters name are created when they are missing.
ClassMethod OnStart(pTimeStarted As %String) As %Status
{
    return ##class(CrunchCo.Setup).Folders($classname())
}

XData ProductionDefinition
{
<Production Name="CrunchCo.Production" TestingEnabled="true" LogGeneralTraceEvents="false">
  <Description>CrunchCo warehouse: SCO raises an issue for each problem. A process for each kind finds out what it can, does what needs no decision, and asks the right person about the rest.</Description>
  <ActorPoolSize>4</ActorPoolSize>

  <Item Name="Bulk Upload Queue Uploads" Category="SCO" ClassName="SC.Core.BP.Service.QueueUploads" PoolSize="1" Enabled="true" Foreground="false" Comment="SCO: looks every Call Interval for files submitted to the bulk upload API and hands each to Bulk Upload Process Job." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="CallInterval">30</Setting>
    <Setting Target="Host" Name="InactivityTimeout">0</Setting>
  </Item>
  <Item Name="Bulk Upload Process Job" Category="SCO" ClassName="SC.Core.BP.Process.ProcessJob" PoolSize="2" Enabled="true" Foreground="false" Comment="SCO: loads one submitted file into the data model." LogTraceEvents="true" Schedule="">
    <Setting Target="Host" Name="InactivityTimeout">0</Setting>
  </Item>
  <Item Name="Queue Issue Analysis" Category="SCO" ClassName="SC.Core.BP.Service.QueueIssueAnalysis" PoolSize="1" Enabled="true" Foreground="false" Comment="SCO: every Call Interval starts one queued issue analysis. SCO ships it at 30 seconds; set to 1 here so that about one hundred new issues are analysed in minutes, not most of an hour." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="CallInterval">1</Setting>
    <Setting Target="Host" Name="InactivityTimeout">0</Setting>
  </Item>
  <Item Name="Run Issue Analysis" Category="SCO" ClassName="SC.Core.BP.Process.RunIssueAnalysisJob" PoolSize="1" Enabled="true" Foreground="false" Comment="SCO: checks a queued analysis and sends the issue to the process named by its KPI (the items in the category Issues)." LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="InactivityTimeout">0</Setting>
  </Item>
  <Item Name="Queue Scenario Analysis" Category="SCO" ClassName="SC.Core.BP.Service.QueueScenarioAnalysis" PoolSize="1" Enabled="true" Foreground="false" Comment="SCO: every Call Interval starts one Scenario Analysis run that was requested. SCO ships it at 30 seconds; set to 2 here, the time a run takes, so that a run is not kept waiting behind ten others." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="CallInterval">2</Setting>
    <Setting Target="Host" Name="InactivityTimeout">0</Setting>
  </Item>
  <Item Name="Run Scenario Analysis" Category="SCO" ClassName="SC.Core.BP.Process.RunScenarioAnalysisJob" PoolSize="1" Enabled="true" Foreground="false" Comment="SCO: runs one Scenario Analysis template: snapshot, transformations, validations, impacts, recommendation." LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="InactivityTimeout">0</Setting>
  </Item>
  <Item Name="Scenario Analysis Call Action" Category="SCO" ClassName="SC.Core.BP.Service.ScenarioAnalysisCallAction" PoolSize="1" Enabled="true" Foreground="false" Comment="SCO: after a run is resolved, sends the chosen option to the template's call action." LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="InactivityTimeout">0</Setting>
  </Item>

  <Item Name="Cube Refresh" Category="Upkeep" ClassName="CrunchCo.Service.CubeRefresh" PoolSize="1" Enabled="true" Foreground="false" Comment="When a record, a setting or the day has changed, updates the facts of our cubes in place. SCO refreshes its own cubes only." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="CallInterval">15</Setting>
  </Item>
  <Item Name="Issue Upkeep" Category="Upkeep" ClassName="CrunchCo.Service.IssueUpkeep" PoolSize="1" Enabled="true" Foreground="false" Comment="Reopens the issue of a record that meets its KPI again, and withdraws the open task of an issue SCO has closed." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="CallInterval">10</Setting>
  </Item>
  <Item Name="Expired Stock" Category="Issues" ClassName="CrunchCo.Process.ExpiredStock" PoolSize="1" Enabled="true" Foreground="false" Comment="KPI CCExpired: a lot past its expiry date. Asks for the write-off and carries it out." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Recheck Later" Category="Upkeep" ClassName="CrunchCo.Process.RecheckLater" PoolSize="1" Enabled="true" Foreground="false" Comment="Waits until a day, then has an issue analysed again." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Warehouse System" Category="Outside systems" ClassName="CrunchCo.Operation.WarehouseSystem" PoolSize="1" Enabled="true" Foreground="false" Comment="Bayline: the state of a lot, and instructions to the warehouse." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="HTTPServer">localhost</Setting>
    <Setting Target="Adapter" Name="HTTPPort">52773</Setting>
    <Setting Target="Adapter" Name="URL">/crunchco/sim/bayline</Setting>
    <Setting Target="Adapter" Name="Credentials">Outside systems</Setting>
    <Setting Target="Host" Name="FailureTimeout">15</Setting>
    <Setting Target="Host" Name="InstructionTimeout">3600</Setting>
    <Setting Target="Host" Name="AlertRetryGracePeriod">60</Setting>
    <Setting Target="Host" Name="RetryInterval">5</Setting>
    <Setting Target="Host" Name="AlertOnError">1</Setting>
  </Item>
  <Item Name="Purchasing System" Category="Outside systems" ClassName="CrunchCo.Operation.PurchasingSystem" PoolSize="1" Enabled="true" Foreground="false" Comment="Ledgerline: write-off postings." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="HTTPServer">localhost</Setting>
    <Setting Target="Adapter" Name="HTTPPort">52773</Setting>
    <Setting Target="Adapter" Name="URL">/crunchco/sim/ledgerline</Setting>
    <Setting Target="Adapter" Name="Credentials">Outside systems</Setting>
    <Setting Target="Host" Name="FailureTimeout">15</Setting>
    <Setting Target="Host" Name="InstructionTimeout">3600</Setting>
    <Setting Target="Host" Name="AlertRetryGracePeriod">60</Setting>
    <Setting Target="Host" Name="RetryInterval">5</Setting>
    <Setting Target="Host" Name="AlertOnError">1</Setting>
  </Item>
  <Item Name="Stock Records" Category="SCO records" ClassName="CrunchCo.Operation.StockRecords" PoolSize="1" Enabled="true" Foreground="false" Comment="The only writer of lots in SCO." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Issue Records" Category="SCO records" ClassName="CrunchCo.Operation.IssueRecords" PoolSize="1" Enabled="true" Foreground="false" Comment="Reopens an issue and has it analysed again, through the REST APIs of SCO." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="HTTPServer">localhost</Setting>
    <Setting Target="Adapter" Name="HTTPPort">52773</Setting>
    <Setting Target="Adapter" Name="URL">/api/SC</Setting>
    <Setting Target="Adapter" Name="Credentials">SCO API</Setting>
    <Setting Target="Host" Name="FailureTimeout">300</Setting>
    <Setting Target="Host" Name="RetryInterval">5</Setting>
    <Setting Target="Host" Name="AlertOnError">1</Setting>
  </Item>
  <Item Name="Store Delivery Overdue" Category="Issues" ClassName="CrunchCo.Process.StoreDeliveryOverdue" PoolSize="1" Enabled="true" Foreground="false" Comment="KPI CCStoreDeliveryOverdue: asks the carrier, records what it says, and asks the role only about a shipment the carrier cannot account for." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Inbound Not Received" Category="Issues" ClassName="CrunchCo.Process.InboundNotReceived" PoolSize="1" Enabled="true" Foreground="false" Comment="KPI CCInboundLate: asks the carrier, records a new date, and asks Receiving or the Buyer when somebody has to act." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Purchase Line Not Shipped" Category="Issues" ClassName="CrunchCo.Process.PurchaseLineNotShipped" PoolSize="1" Enabled="true" Foreground="false" Comment="KPI CCPurchaseLinesLate: asks the supplier for a date and records it when cover holds." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Late To Pack" Category="Issues" ClassName="CrunchCo.Process.LateToPack" PoolSize="1" Enabled="true" Foreground="false" Comment="KPI CCLateToPack: releases the line or moves it up the pick list." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Ship This Week" Category="Issues" ClassName="CrunchCo.Process.ShipThisWeek" PoolSize="1" Enabled="true" Foreground="false" Comment="KPI CCShipThisWeek: has a lot picked first while stores still take it." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Await Supplier Reply" Category="Upkeep" ClassName="CrunchCo.Process.AwaitSupplierReply" PoolSize="1" Enabled="true" Foreground="false" Comment="Puts a question to a supplier and waits for the reply up to the hours set for that supplier." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Order Line Date" Category="Upkeep" ClassName="CrunchCo.Process.OrderLineDate" PoolSize="1" Enabled="true" Foreground="false" Comment="Writes a ship date or a cancellation to Ledgerline and then to SCO." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Carrier Tracking UPS" Category="Outside systems" ClassName="CrunchCo.Operation.CarrierTracking" PoolSize="1" Enabled="true" Foreground="false" Comment="UPS: where a shipment is, traces and claims." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="HTTPServer">localhost</Setting>
    <Setting Target="Adapter" Name="HTTPPort">52773</Setting>
    <Setting Target="Adapter" Name="URL">/crunchco/sim/ups</Setting>
    <Setting Target="Adapter" Name="Credentials">Outside systems</Setting>
    <Setting Target="Host" Name="FailureTimeout">15</Setting>
    <Setting Target="Host" Name="InstructionTimeout">3600</Setting>
    <Setting Target="Host" Name="AlertRetryGracePeriod">60</Setting>
    <Setting Target="Host" Name="RetryInterval">5</Setting>
    <Setting Target="Host" Name="AlertOnError">1</Setting>
  </Item>
  <Item Name="Carrier Tracking FedEx" Category="Outside systems" ClassName="CrunchCo.Operation.CarrierTracking" PoolSize="1" Enabled="true" Foreground="false" Comment="FedEx: where a shipment is, traces and claims." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="HTTPServer">localhost</Setting>
    <Setting Target="Adapter" Name="HTTPPort">52773</Setting>
    <Setting Target="Adapter" Name="URL">/crunchco/sim/fedex</Setting>
    <Setting Target="Adapter" Name="Credentials">Outside systems</Setting>
    <Setting Target="Host" Name="FailureTimeout">15</Setting>
    <Setting Target="Host" Name="InstructionTimeout">3600</Setting>
    <Setting Target="Host" Name="AlertRetryGracePeriod">60</Setting>
    <Setting Target="Host" Name="RetryInterval">5</Setting>
    <Setting Target="Host" Name="AlertOnError">1</Setting>
  </Item>
  <Item Name="Carrier Tracking DHL" Category="Outside systems" ClassName="CrunchCo.Operation.CarrierTracking" PoolSize="1" Enabled="true" Foreground="false" Comment="DHL: where a shipment is, traces and claims." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="HTTPServer">localhost</Setting>
    <Setting Target="Adapter" Name="HTTPPort">52773</Setting>
    <Setting Target="Adapter" Name="URL">/crunchco/sim/dhl</Setting>
    <Setting Target="Adapter" Name="Credentials">Outside systems</Setting>
    <Setting Target="Host" Name="FailureTimeout">15</Setting>
    <Setting Target="Host" Name="InstructionTimeout">3600</Setting>
    <Setting Target="Host" Name="AlertRetryGracePeriod">60</Setting>
    <Setting Target="Host" Name="RetryInterval">5</Setting>
    <Setting Target="Host" Name="AlertOnError">1</Setting>
  </Item>
  <Item Name="Supplier Messages" Category="Outside systems" ClassName="CrunchCo.Operation.SupplierMessages" PoolSize="1" Enabled="true" Foreground="false" Comment="Questions to suppliers, one file each." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="FilePath">/external/crunchco/suppliers/out</Setting>
  </Item>
  <Item Name="Supplier Replies" Category="Outside systems" ClassName="CrunchCo.Service.SupplierReplies" PoolSize="1" Enabled="true" Foreground="false" Comment="Replies from suppliers, one file each." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="FilePath">/external/crunchco/suppliers/in</Setting>
    <Setting Target="Adapter" Name="FileSpec">*.json</Setting>
    <Setting Target="Adapter" Name="ArchivePath">/external/crunchco/suppliers/archive</Setting>
    <Setting Target="Adapter" Name="CallInterval">5</Setting>
  </Item>
  <Item Name="Outgoing Mail" Category="Outside systems" ClassName="CrunchCo.Operation.OutgoingMail" PoolSize="1" Enabled="true" Foreground="false" Comment="Messages to stores and head office. Change the class to CrunchCo.Operation.OutgoingEmail to send them by email." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="FilePath">/external/crunchco/mail</Setting>
  </Item>
  <Item Name="Shipment Records" Category="SCO records" ClassName="CrunchCo.Operation.ShipmentRecords" PoolSize="1" Enabled="true" Foreground="false" Comment="The only writer of shipments and tracking records in SCO." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Order Records" Category="SCO records" ClassName="CrunchCo.Operation.OrderRecords" PoolSize="1" Enabled="true" Foreground="false" Comment="The only writer of purchase order lines in SCO." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Supplier Simulator" Category="Test environment" ClassName="CrunchCoSim.Suppliers" PoolSize="1" Enabled="true" Foreground="false" Comment="Test environment only: stands in for the suppliers and replies to their files." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="FilePath">/external/crunchco/suppliers/out</Setting>
    <Setting Target="Adapter" Name="FileSpec">*.json</Setting>
    <Setting Target="Adapter" Name="ArchivePath">/external/crunchco/suppliers/archive</Setting>
    <Setting Target="Adapter" Name="CallInterval">10</Setting>
    <Setting Target="Host" Name="ReplyPath">/external/crunchco/suppliers/in/</Setting>
  </Item>
  <Item Name="Component Short" Category="Issues" ClassName="CrunchCo.Process.ComponentShort" PoolSize="1" Enabled="true" Foreground="false" Comment="KPI CCComponentShort: checks the count and the late deliveries, has Scenario Analysis work out the options, and asks which order to bring forward." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Component Over" Category="Issues" ClassName="CrunchCo.Process.ComponentOver" PoolSize="1" Enabled="true" Foreground="false" Comment="KPI CCComponentOver: has Scenario Analysis work out the effect of cancelling open order lines, and asks the Buyer." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Carry Out Option" Category="Issues" ClassName="CrunchCo.Process.CarryOutOption" PoolSize="1" Enabled="true" Foreground="false" Comment="The call action of both Scenario Analysis templates: sends the request or the cancellations." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Scenario Analysis" Category="SCO records" ClassName="CrunchCo.Operation.ScenarioAnalysis" PoolSize="1" Enabled="true" Foreground="false" Comment="Starts, reads and resolves Scenario Analysis runs through the REST API of SCO." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="HTTPServer">localhost</Setting>
    <Setting Target="Adapter" Name="HTTPPort">52773</Setting>
    <Setting Target="Adapter" Name="URL">/api/SC/scsam/v1</Setting>
    <Setting Target="Adapter" Name="Credentials">SCO API</Setting>
    <Setting Target="Host" Name="FailureTimeout">15</Setting>
    <Setting Target="Host" Name="RetryInterval">5</Setting>
    <Setting Target="Host" Name="AlertOnError">1</Setting>
  </Item>
  <Item Name="Humidity" Category="Issues" ClassName="CrunchCo.Process.Humidity" PoolSize="1" Enabled="true" Foreground="false" Comment="KPI CCHumidity: counts what a humid spell exposes and asks whether to send the handling instruction." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Humidity Spells" Category="Upkeep" ClassName="CrunchCo.Process.HumiditySpells" PoolSize="1" Enabled="true" Foreground="false" Comment="Takes in a forecast or a reading and keeps one SCO exception for each humid spell." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Putting Aside" Category="Upkeep" ClassName="CrunchCo.Process.PuttingAside" PoolSize="1" Enabled="true" Foreground="false" Comment="Puts an issue aside until a day." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Head Office Decision" Category="Upkeep" ClassName="CrunchCo.Process.HeadOfficeDecision" PoolSize="1" Enabled="true" Foreground="false" Comment="Carries out what head office decided about short-dated stock." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Screens" Category="Screens" ClassName="CrunchCo.Service.Screens" PoolSize="0" Enabled="true" Foreground="false" Comment="What the screens ask for beyond the calls of SCO. Called through the web application." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Humidity Sensor" Category="Outside systems" ClassName="CrunchCo.Service.HumiditySensor" PoolSize="0" Enabled="true" Foreground="false" Comment="Readings sent by the sensor at the dock doors. Called through the web application." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Humidity Forecast" Category="Outside systems" ClassName="CrunchCo.Service.HumidityForecast" PoolSize="1" Enabled="true" Foreground="false" Comment="Has the forecast of each warehouse fetched every few hours." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="CallInterval">30</Setting>
  </Item>
  <Item Name="Weather Service" Category="Outside systems" ClassName="CrunchCo.Operation.WeatherService" PoolSize="1" Enabled="true" Foreground="false" Comment="The humidity forecast for a place." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="HTTPPort">8080</Setting>
    <Setting Target="Adapter" Name="URL">/v1</Setting>
    <Setting Target="Host" Name="FailureTimeout">15</Setting>
    <Setting Target="Host" Name="RetryInterval">5</Setting>
    <Setting Target="Host" Name="AlertOnError">1</Setting>
  </Item>
  <Item Name="Weekly Report" Category="Outside systems" ClassName="CrunchCo.Service.WeeklyReport" PoolSize="1" Enabled="true" Foreground="false" Comment="Sends head office the short-dated stock report on the day in the setting ReportDay." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="CallInterval">60</Setting>
  </Item>
  <Item Name="Humidity Records" Category="SCO records" ClassName="CrunchCo.Operation.HumidityRecords" PoolSize="1" Enabled="true" Foreground="false" Comment="The only writer of humidity readings and of the SCO exception for a humid spell." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Ens.Alert" Category="Upkeep" ClassName="CrunchCo.Operation.IntegrationAlerts" PoolSize="1" Enabled="true" Foreground="false" Comment="Keeps an SCO exception for an outside system that failed." LogTraceEvents="false" Schedule="">
  </Item>
  <Item Name="Dock Sensor Simulator" Category="Test environment" ClassName="CrunchCoSim.DockSensor" PoolSize="1" Enabled="true" Foreground="false" Comment="Test environment only: stands in for the sensor at the dock doors." LogTraceEvents="false" Schedule="">
    <Setting Target="Adapter" Name="CallInterval">300</Setting>
  </Item>
  <Item Name="Warehouse Manager" Category="Roles" ClassName="EnsLib.Workflow.Operation" PoolSize="1" Enabled="true" Foreground="false" Comment="Tasks for the warehouse manager." LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="AutoCreateRole">1</Setting>
  </Item>
  <Item Name="Buyer" Category="Roles" ClassName="EnsLib.Workflow.Operation" PoolSize="1" Enabled="true" Foreground="false" Comment="Tasks for the buyer." LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="AutoCreateRole">1</Setting>
  </Item>
  <Item Name="Receiving" Category="Roles" ClassName="EnsLib.Workflow.Operation" PoolSize="1" Enabled="true" Foreground="false" Comment="Tasks for the receiving lead." LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="AutoCreateRole">1</Setting>
  </Item>
  <Item Name="Packing" Category="Roles" ClassName="EnsLib.Workflow.Operation" PoolSize="1" Enabled="true" Foreground="false" Comment="Tasks for the packing lead." LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="AutoCreateRole">1</Setting>
  </Item>
  <Item Name="Inventory Control" Category="Roles" ClassName="EnsLib.Workflow.Operation" PoolSize="1" Enabled="true" Foreground="false" Comment="Tasks for the inventory controller." LogTraceEvents="false" Schedule="">
    <Setting Target="Host" Name="AutoCreateRole">1</Setting>
  </Item>
</Production>
}

}
