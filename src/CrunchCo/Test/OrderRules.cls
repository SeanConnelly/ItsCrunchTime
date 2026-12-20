/// The advice on open order lines and the basket outlook, for 11 Dec 2026 on the contest's dataset as it is loaded. Run it
/// after a reset. Each change of data is rolled back.
Class CrunchCo.Test.OrderRules Extends %UnitTest.TestCase
{

Method OnBeforeOneTest(name As %String) As %Status
{
    tstart
    return ##class(CrunchCo.Settings).Set("AsOfDate", "2026-12-11")
}

Method OnAfterOneTest(name As %String) As %Status
{
    trollback
    return $$$OK
}

Method Change(sql As %String, args...)
{
    set result = ##class(%SQL.Statement).%ExecDirect(, sql, args...)
    do $$$AssertTrue(result.%SQLCODE >= 0, "Changed: "_sql)
    do $$$AssertStatusOK(##class(CrunchCo.OrderRules).Refresh(), "Worked out again")
}

Method Count(action As %String, component As %String = "PART") As %Integer
{
    &sql(select count(*) into :n from CrunchCo.OrderAdvice where Action = :action and Component %STARTSWITH :component)
    return n
}

/// Cancel, review, chase or keep: one of them for each line.
Method TestEveryOpenLineHasOneAnswer()
{
    do $$$AssertStatusOK(##class(CrunchCo.OrderRules).Refresh(), "Worked out")
    &sql(select count(*) into :lines from CrunchCo.OrderAdvice)
    do $$$AssertEquals(..Count("CANCEL") + ..Count("REVIEW") + ..Count("CHASE") + ..Count("KEEP"), lines, "One answer for each of "_lines)
    do $$$AssertTrue(..Count("CANCEL") > 50, "Lines to cancel: "_..Count("CANCEL"))
}

/// A cancellation never makes a component short in any case tested.
Method TestCancellingHoldsUpNoBasket()
{
    set parts = ##class(%SQL.Statement).%ExecDirect(, "select distinct %EXACT(Component) as part from CrunchCo.OrderAdvice where Action = ?", "CANCEL")
    while parts.%Next() {
        set lines = ##class(CrunchCo.OrderAdvice).Lines(parts.%Get("part"), "CANCEL"), gone = []
        for i = 1:1:$listlength(lines) { do gone.%Push($list(lines, i)) }
        do $$$AssertEquals(##class(%DynamicObject).%FromJSON(##class(CrunchCo.OrderRules).Effect(parts.%Get("part"), gone.%ToJSON())).units, 0, parts.%Get("part"))
    }
}

/// Without the lines that only keep the minimum, no basket waits either, and the stock does fall below it.
Method TestMinimumLinesHoldUpNoBasket()
{
    set parts = ##class(%SQL.Statement).%ExecDirect(, "select distinct %EXACT(Component) as part from CrunchCo.OrderAdvice where Reason = ?", "MINIMUM"), seen = 0
    while parts.%Next() {
        set lines = ##class(CrunchCo.OrderAdvice).Lines(parts.%Get("part"), "CANCEL,MINIMUM"), gone = [], seen = seen + 1
        for i = 1:1:$listlength(lines) { do gone.%Push($list(lines, i)) }
        set effect = ##class(%DynamicObject).%FromJSON(##class(CrunchCo.OrderRules).Effect(parts.%Get("part"), gone.%ToJSON()))
        do $$$AssertEquals(effect.units, 0, parts.%Get("part"))
        do $$$AssertTrue((effect.below > 0) && (effect.least < effect.minimum), effect.least_" units, minimum "_effect.minimum)
    }
    do $$$AssertTrue(seen > 0, seen_" components have them")
}

/// A component that stays short is kept for the basket that earns most for each unit, and enough of the others wait.
Method TestKeptForTheBasketsThatEarnMost()
{
    set kept = ##class(%DynamicObject).%FromJSON(##class(CrunchCo.OrderRules).Reserve("PART008", 339, 13)), found = 0, wait = kept.wait.%GetIterator()
    while wait.%GetNext(.basket, .number) {
        &sql(select quantity into :each from SC_Data.BOM where productId = :basket and itemId = 'PART008')
        set found = found + (number * each)
        do $$$AssertTrue(kept.keep.%ToJSON() '[ basket, basket_" waits and is not kept for")
    }
    do $$$AssertTrue(found >= 339, found_" units found")
    do $$$AssertTrue(kept.keep.%Size() > 0, "Kept for "_kept.keep.%ToJSON())
}

/// With no plan for a basket, nothing is cancelled for the components in it.
Method TestNoPlanNoAdvice()
{
    do ..Change("delete from SC_Data.DemandPlan where productId = ?", "PROD008")
    set parts = ##class(%SQL.Statement).%ExecDirect(, "select itemId from SC_Data.BOM where productId = ?", "PROD008")
    while parts.%Next() {
        do $$$AssertEquals(..Count("CANCEL", parts.%Get("itemId")), 0, parts.%Get("itemId")_" has nothing to cancel")
        do $$$AssertEquals(##class(CrunchCo.OrderRules).Stopped(parts.%Get("itemId")), "plan", "because of the plan")
    }
    do $$$AssertTrue(..Count("CANCEL") > 0, "Other components still have")
}

/// When store orders nearly stop arriving, nothing is cancelled.
Method TestNoStoreOrdersNoAdvice()
{
    do ..Change("update SC_Data.SalesOrder set orderPlacedDate = ? where orderPlacedDate > ?", "2026-12-04 09:00:00", "2026-12-04 09:00:00")
    do $$$AssertEquals(..Count("CANCEL") + ..Count("REVIEW"), 0, "Nothing to cancel")
}

/// A lot without an expiry date cannot be counted.
Method TestUnreadableStockNoAdvice()
{
    do ..Change("update SC_Data.ProductInventory set expirationDate = null where productId = ?", "PART014")
    do $$$AssertEquals(..Count("CANCEL", "PART014"), 0, "Nothing to cancel")
    do $$$AssertEquals(##class(CrunchCo.OrderRules).Stopped("PART014"), "record", "because of the record")
}

/// The need grows: lines that nothing needed are needed.
Method TestMoreDemandFewerCancellations()
{
    set before = ..Count("CANCEL")
    do ..Change("update SC_Data.DemandPlan set quantity = quantity * 4")
    do $$$AssertTrue(..Count("CANCEL") < before, before_" lines, then "_..Count("CANCEL"))
}

}
