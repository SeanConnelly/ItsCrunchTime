/// How soon it has to be dealt with: 1 today, 2 within three days, 3 within a week, 4 later.
Class CrunchCo.Rule.Urgency Extends Ens.Rule.Definition
{

Parameter RuleAssistClass = "Ens.Rule.GeneralBusinessRuleAssist";

XData RuleDefinition [ XMLNamespace = "http://www.intersystems.com/rule" ]
{
<ruleDefinition alias="" context="CrunchCo.Rule.Weight" production="">
<ruleSet name="" effectiveBegin="" effectiveEnd="">
<rule name="Urgency">
<when condition="DaysLeft&lt;=0"><return>1</return></when>
<when condition="DaysLeft&lt;=3"><return>2</return></when>
<when condition="DaysLeft&lt;=7"><return>3</return></when>
<otherwise><return>4</return></otherwise>
</rule>
</ruleSet>
</ruleDefinition>
}

}
