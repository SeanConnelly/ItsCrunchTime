/// How much is at stake: 1 the most, 3 the least.
Class CrunchCo.Rule.Severity Extends Ens.Rule.Definition
{

Parameter RuleAssistClass = "Ens.Rule.GeneralBusinessRuleAssist";

XData RuleDefinition [ XMLNamespace = "http://www.intersystems.com/rule" ]
{
<ruleDefinition alias="" context="CrunchCo.Rule.Weight" production="">
<ruleSet name="" effectiveBegin="" effectiveEnd="">
<rule name="Severity">
<when condition="Share&gt;=0.5"><return>1</return></when>
<when condition="Share&gt;=0.2"><return>2</return></when>
<otherwise><return>3</return></otherwise>
</rule>
</ruleSet>
</ruleDefinition>
}

}
