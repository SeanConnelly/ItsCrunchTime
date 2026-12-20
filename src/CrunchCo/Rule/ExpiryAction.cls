/// What to do about a lot that becomes short-dated soon: pick it first, or ask.
Class CrunchCo.Rule.ExpiryAction Extends Ens.Rule.Definition
{

Parameter RuleAssistClass = "Ens.Rule.GeneralBusinessRuleAssist";

XData RuleDefinition [ XMLNamespace = "http://www.intersystems.com/rule" ]
{
<ruleDefinition alias="" context="CrunchCo.Rule.ExpiryFacts" production="">
<ruleSet name="" effectiveBegin="" effectiveEnd="">
<rule name="ExpiryAction">
<when condition="Used&gt;=Units"><return>"PickFirst"</return></when>
<otherwise><return>"Ask"</return></otherwise>
</rule>
</ruleSet>
</ruleDefinition>
}

}
