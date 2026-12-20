/// What the rule Humidity Action looks at.
Class CrunchCo.Rule.HumidityFacts Extends %Persistent
{

/// Set by the rule engine: the process that asked.
Property %Process As Ens.BusinessProcess [ Transient ];

/// Days above the limit.
Property DaysAbove As %Integer;

Property Peak As %Numeric;

/// Units that damp air harms, on hand or due in the spell.
Property Exposed As %Integer;

}
