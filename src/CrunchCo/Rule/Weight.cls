/// What the rules Severity and Urgency look at.
Class CrunchCo.Rule.Weight Extends %Persistent
{

/// Set by the rule engine: the process that asked.
Property %Process As Ens.BusinessProcess [ Transient ];

/// The issue's quantity as a share (0 to 1) of the largest open quantity of its kind.
Property Share As %Numeric(SCALE = 2) [ InitialExpression = 1 ];

/// Days left until it is due; 0 or less when that day has come.
Property DaysLeft As %Integer [ InitialExpression = 0 ];

}
