/// What to do about an order line that has not shipped, from what its supplier has said.
Class CrunchCo.Rule.SupplierAnswer Extends Ens.Rule.Definition
{

Parameter RuleAssistClass = "Ens.Rule.GeneralBusinessRuleAssist";

XData RuleDefinition [ XMLNamespace = "http://www.intersystems.com/rule" ]
{
<ruleDefinition alias="" context="CrunchCo.Rule.SupplierAnswerFacts" production="">
<ruleSet name="" effectiveBegin="" effectiveEnd="">
<rule name="SupplierAnswer">
<when condition="Replied=1&amp;&amp;ClosedShort=1"><return>"CloseShort"</return></when>
<when condition="Replied=1&amp;&amp;BreaksCover=0"><return>"Record"</return></when>
<when condition="Replied=1"><return>"Decide"</return></when>
<when condition="Waiting=1"><return>"Wait"</return></when>
<when condition="Asked=1"><return>"NoReply"</return></when>
<when condition="Method=&quot;telephone&quot;"><return>"Telephone"</return></when>
<otherwise><return>"Ask"</return></otherwise>
</rule>
</ruleSet>
</ruleDefinition>
}

}
