/// What the rule Supplier Answer looks at.
Class CrunchCo.Rule.SupplierAnswerFacts Extends %Persistent
{

/// Set by the rule engine: the process that asked.
Property %Process As Ens.BusinessProcess [ Transient ];

/// How the supplier is contacted: request or telephone.
Property Method As %String;

Property Asked As %Boolean;

/// Asked, not replied, and its time is not up.
Property Waiting As %Boolean;

Property Replied As %Boolean;

Property ClosedShort As %Boolean;

/// The date it gave makes the component shorter.
Property BreaksCover As %Boolean;

}
