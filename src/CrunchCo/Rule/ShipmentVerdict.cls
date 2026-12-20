/// What a carrier's answer means: Delivered, NewDate (on its way, with a date), or Lost.
Class CrunchCo.Rule.ShipmentVerdict Extends Ens.Rule.Definition
{

Parameter RuleAssistClass = "Ens.Rule.GeneralBusinessRuleAssist";

XData RuleDefinition [ XMLNamespace = "http://www.intersystems.com/rule" ]
{
<ruleDefinition alias="" context="CrunchCo.Rule.ShipmentFacts" production="">
<ruleSet name="" effectiveBegin="" effectiveEnd="">
<rule name="ShipmentVerdict">
<when condition="Status=&quot;Delivered&quot;&amp;&amp;HasDeliveryTime=1"><return>"Delivered"</return></when>
<when condition="Status=&quot;InTransit&quot;&amp;&amp;DaysToEstimate&gt;=0&amp;&amp;DaysWithoutScan&lt;NoScanLimit"><return>"NewDate"</return></when>
<otherwise><return>"Lost"</return></otherwise>
</rule>
</ruleSet>
</ruleDefinition>
}

}
