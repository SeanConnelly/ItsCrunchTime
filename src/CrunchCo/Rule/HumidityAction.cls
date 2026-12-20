/// Which option to recommend for a humid spell.
Class CrunchCo.Rule.HumidityAction Extends Ens.Rule.Definition
{

Parameter RuleAssistClass = "Ens.Rule.GeneralBusinessRuleAssist";

XData RuleDefinition [ XMLNamespace = "http://www.intersystems.com/rule" ]
{
<ruleDefinition alias="" context="CrunchCo.Rule.HumidityFacts" production="">
<ruleSet name="" effectiveBegin="" effectiveEnd="">
<rule name="HumidityAction">
<when condition="Exposed&gt;0&amp;&amp;DaysAbove&gt;0"><return>"Send"</return></when>
<otherwise><return>"None"</return></otherwise>
</rule>
</ruleSet>
</ruleDefinition>
}

}
