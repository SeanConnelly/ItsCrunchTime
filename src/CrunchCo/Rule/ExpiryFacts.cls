/// What the rule Expiry Action looks at.
Class CrunchCo.Rule.ExpiryFacts Extends %Persistent
{

/// Set by the rule engine: the process that asked.
Property %Process As Ens.BusinessProcess [ Transient ];

/// Units in the lot.
Property Units As %Integer;

/// Units that orders and the plan will use before the lot becomes short-dated.
Property Used As %Integer;

}
