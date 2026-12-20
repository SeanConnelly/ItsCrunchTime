/// Which of two cancellations is better.
Class CrunchCo.Rule.RecommendCancellation Extends Ens.Rule.Definition [ DependsOn = CrunchCo.Scenario.Excess ]
{

Parameter RuleAssistClass = "Ens.Rule.GeneralBusinessRuleAssist";

XData RuleDefinition [ XMLNamespace = "http://www.intersystems.com/rule" ]
{
<ruleDefinition alias="" context="SC.Core.BP.Message.ComparatorContext" production="">
<ruleSet name="" effectiveBegin="" effectiveEnd="">
<rule name="compare">
<when condition="1"><return>CCBetterCancellation(optionA,optionB)</return></when>
</rule>
</ruleSet>
</ruleDefinition>
}

}
