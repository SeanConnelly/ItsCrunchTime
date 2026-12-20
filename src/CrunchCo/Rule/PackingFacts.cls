/// What the rule Packing Action looks at.
Class CrunchCo.Rule.PackingFacts Extends %Persistent
{

/// Set by the rule engine: the process that asked.
Property %Process As Ens.BusinessProcess [ Transient ];

/// The pick state in the warehouse system: NotReleased, Released or Shipped.
Property State As %String;

/// Another late line needs the same component and stock cannot give both.
Property FoughtOver As %Boolean;

}
