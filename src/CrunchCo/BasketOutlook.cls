/// Which baskets can be packed on the day they are wanted, day by day, for one view of demand. Worked out by
/// <class>CrunchCo.OrderRules</class> with the advice on order lines, from the same records.
/// sco-lint allow R01: SCO has no object for baskets that can be packed on a day
Class CrunchCo.BasketOutlook Extends %Persistent
{

/// plan or recent: the demand plan, or the rate stores have ordered at in the last six days. With "-hold", scarce
/// components are kept for the baskets that earn most for each unit of them.
Property Name As %String(MAXLEN = 32) [ Required ];

Property Body As %Stream.GlobalCharacter;

Index ByName On Name [ Unique ];

/// One outlook, or "" when it has not been worked out.
ClassMethod Read(name As %String) As %DynamicObject
{
    set outlook = ..ByNameOpen(name)
    return $select($isobject(outlook): ##class(%DynamicObject).%FromJSON(outlook.Body), 1: "")
}

}
