/// Which of two order lines is better to bring forward.
Class CrunchCo.Rule.RecommendOrderLine Extends Ens.Rule.Definition [ DependsOn = CrunchCo.Scenario.Shortage ]
{

Parameter RuleAssistClass = "Ens.Rule.GeneralBusinessRuleAssist";

XData RuleDefinition [ XMLNamespace = "http://www.intersystems.com/rule" ]
{
<ruleDefinition alias="" context="SC.Core.BP.Message.ComparatorContext" production="">
<ruleSet name="" effectiveBegin="" effectiveEnd="">
<rule name="compare">
<when condition="1"><return>CCBetterLine(optionA,optionB)</return></when>
</rule>
</ruleSet>
</ruleDefinition>
}

}
