Include %occStatus

/// The steps of the Scenario Analysis template CCExcess (excess-template.json): cancel the open order lines of a component
/// that are not needed, also those that only keep the minimum stock, all the lines to review as well, or none. <class>CrunchCo.OrderRules</class> says which line is which.
Class CrunchCo.Scenario.Excess Extends Ens.Rule.FunctionSet
{

/// The possibilities.
ClassMethod Choices(productId As %String, samRunContext As %DynamicObject) As %ListOfDataTypes
{
    set list = ##class(%ListOfDataTypes).%New()
    if ##class(CrunchCo.OrderAdvice).Units(productId, "CANCEL") do list.Insert("cancel")
    if ##class(CrunchCo.OrderAdvice).Units(productId, "MINIMUM") do list.Insert("minimum")
    if ##class(CrunchCo.OrderAdvice).Units(productId, "HARDER") do list.Insert("review")
    do list.Insert("none")
    return list
}

/// The answers a choice takes in.
ClassMethod Actions(choice As %String) As %String
{
    return $case(choice, "cancel": "CANCEL", "minimum": "CANCEL,MINIMUM", "review": "CANCEL,REVIEW", : "")
}

/// Cancel the lines on the copy of the data. Each line is kept with the possibility: what is cancelled later is what was tried.
ClassMethod Cancel(choice As %String, productId As %String, samRunContext As %DynamicObject, snapshot As SC.Core.Analytics.SAM.Data.Internal.Snapshot) As %Status
{
    set lines = ##class(CrunchCo.OrderAdvice).Lines(productId, ..Actions(choice))
    for i = 1:1:$listlength(lines) {
        do ##class(CrunchCo.Projection).Query(snapshot, "update SC_Data.PurchaseOrderLine set status = ? where uid = ?", "CANCELLED", $list(lines, i))
        do snapshot.AddContext("", "", "line"_i, $list(lines, i))
    }
    do snapshot.AddContext("", "", "choice", choice)
    return $$$OK
}

/// SCO needs one validation for each change: a cancellation may not make the component short in the days checked for a shortage.
ClassMethod KeepsCover(productId As %String, samRunContext As %DynamicObject, snapshot As SC.Core.Analytics.SAM.Data.Internal.Snapshot) As %Boolean
{
    set days = ##class(CrunchCo.Settings).Get("ShortageWindowDays")
    return ##class(CrunchCo.Projection).Run(productId, days, snapshot).short <= ##class(CrunchCo.Projection).Run(productId, days).short
}

/// What is not spent.
ClassMethod Saved(productId As %String, samRunContext As %DynamicObject, snapshot As SC.Core.Analytics.SAM.Data.Internal.Snapshot) As %String
{
    set gone = ..Gone(productId, snapshot), saved = 0, rows = ##class(CrunchCo.OrderAdvice).Rows(productId)
    while rows.%Next() { if gone [ (""""_rows.%Get("LineId")_"""") set saved = saved + rows.%Get("Value") }
    return saved
}

/// Units the component is more short by in the hardest case tested.
ClassMethod UnitsShort(productId As %String, samRunContext As %DynamicObject, snapshot As SC.Core.Analytics.SAM.Data.Internal.Snapshot) As %String
{
    return ##class(%DynamicObject).%FromJSON(##class(CrunchCo.OrderRules).Effect(productId, ..Gone(productId, snapshot))).units
}

/// Baskets that could wait for those units.
ClassMethod BasketsWait(productId As %String, samRunContext As %DynamicObject, snapshot As SC.Core.Analytics.SAM.Data.Internal.Snapshot) As %String
{
    return ##class(%DynamicObject).%FromJSON(##class(CrunchCo.OrderRules).Effect(productId, ..Gone(productId, snapshot))).baskets
}

/// Units that stock falls below its minimum when all goes to plan.
ClassMethod BelowMinimum(productId As %String, samRunContext As %DynamicObject, snapshot As SC.Core.Analytics.SAM.Data.Internal.Snapshot) As %String
{
    return ##class(%DynamicObject).%FromJSON(##class(CrunchCo.OrderRules).Effect(productId, ..Gone(productId, snapshot))).below
}

/// The lines cancelled on the copy, as a JSON list. The copy gives identifiers in upper case.
ClassMethod Gone(productId As %String, snapshot As SC.Core.Analytics.SAM.Data.Internal.Snapshot) As %String [ Private ]
{
    set rows = ##class(CrunchCo.Projection).Query(snapshot, "select uid from SC_Data.PurchaseOrderLine where productId = ? and status = ?", productId, "CANCELLED")
    while rows.%Next() { set cancelled($zconvert(rows.%Get("uid"), "U")) = "" }
    set list = [], rows = ##class(CrunchCo.OrderAdvice).Rows(productId)
    while rows.%Next() { if $data(cancelled($zconvert(rows.%Get("LineId"), "U"))) do list.%Push(rows.%Get("LineId")) }
    return list.%ToJSON()
}

/// For the rule Recommend Cancellation: the fewest baskets that could wait, then stock least below its minimum, then the most not spent.
ClassMethod CCBetterCancellation(optionA As %DynamicObject, optionB As %DynamicObject) As %String
{
    if +optionA.CCBasketsWait '= +optionB.CCBasketsWait return $select(optionA.CCBasketsWait < optionB.CCBasketsWait: "A", 1: "B")
    if +optionA.CCBelowMinimum '= +optionB.CCBelowMinimum return $select(optionA.CCBelowMinimum < optionB.CCBelowMinimum: "A", 1: "B")
    if +optionA.CCSaved '= +optionB.CCSaved return $select(optionA.CCSaved > optionB.CCSaved: "A", 1: "B")
    return "equal"
}

}
