/// What to do about a store order line that is late to pack.
Class CrunchCo.Rule.PackingAction Extends Ens.Rule.Definition
{

Parameter RuleAssistClass = "Ens.Rule.GeneralBusinessRuleAssist";

XData RuleDefinition [ XMLNamespace = "http://www.intersystems.com/rule" ]
{
<ruleDefinition alias="" context="CrunchCo.Rule.PackingFacts" production="">
<ruleSet name="" effectiveBegin="" effectiveEnd="">
<rule name="PackingAction">
<when condition="State=&quot;Shipped&quot;"><return>"Shipped"</return></when>
<when condition="FoughtOver=1"><return>"Ask"</return></when>
<when condition="State=&quot;NotReleased&quot;"><return>"Release"</return></when>
<when condition="State=&quot;Released&quot;"><return>"MoveUp"</return></when>
<otherwise><return>"Unknown"</return></otherwise>
</rule>
</ruleSet>
</ruleDefinition>
}

}
