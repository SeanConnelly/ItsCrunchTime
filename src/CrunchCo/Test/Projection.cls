/// The projection on the loaded data, counted for 11 Dec 2026. The figures are the ones expected
/// from the contest's dataset; each change of data is rolled back.
Class CrunchCo.Test.Projection Extends %UnitTest.TestCase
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

/// Change rows inside the test's transaction.
Method Change(sql As %String, args...)
{
    set result = ##class(%SQL.Statement).%ExecDirect(, sql, args...)
    do $$$AssertTrue(result.%SQLCODE >= 0, "Changed: "_sql)
}

Method TestShortForThePlan()
{
    set run = ##class(CrunchCo.Projection).Run("PART008", 14)
    do $$$AssertEquals(run.short, 339, "Dark Chocolate Santas: units short")
    do $$$AssertEquals(run.lowestDate, "2026-12-24", "on")
    do $$$AssertEquals(run.firstShort, "2026-12-22", "first short on")
    do $$$AssertEquals(run.basis, "plan", "against")
    do $$$AssertEquals(run.basketsShort, 97, "baskets")
    // two baskets hold them, at $59.99 and $54.99: the average is by how many of each are planned
    set sales = ##class(CrunchCo.Projection).SalesShort(run)
    do $$$AssertTrue((sales > (97 * 54.99)) && (sales < (97 * 59.99)), "Sales short, between the two prices: "_sales)
    do ..Change("delete from SC_Data.DemandPlan where productId = ?", "PROD008")
    set run = ##class(CrunchCo.Projection).Run("PART008", 14)
    do $$$AssertEquals(##class(CrunchCo.Projection).SalesShort(run), run.basketsShort * 59.99, "Only Chocolate Deluxe planned: its price")
}

Method TestShortForOrders()
{
    set run = ##class(CrunchCo.Projection).Run("PART001", 14)
    do $$$AssertEquals(run.canShip, 70, "Candy Canes that can ship")
    do $$$AssertEquals(run.days.%Get(0).need, 78, "needed today")
    do $$$AssertEquals(run.short, 8, "short")
    do $$$AssertEquals(run.basis, "orders", "against")
    do $$$AssertEquals(run.basketsShort, 4, "baskets that have to wait")
}

Method TestLevels()
{
    set (short, over) = ""
    set rows = ##class(%SQL.Statement).%ExecDirect(, "select distinct itemId from SC_Data.BOM order by itemId")
    while rows.%Next() {
        set level = ##class(CrunchCo.Projection).Level(rows.%Get("itemId"))
        if level = "Short" set short = short_$listbuild(rows.%Get("itemId"))
        if level = "Over" set over = over_$listbuild(rows.%Get("itemId"))
    }
    do $$$AssertEquals($listtostring(short), "PART001,PART008", "Short")
    do $$$AssertEquals($listtostring(over), "PART002,PART005,PART006,PART007,PART009,PART010,PART011,PART012,PART013,PART014", "Over")
}

/// Stock that becomes short-dated leaves, unless the need uses it first.
Method TestShortDatedStockLeaves()
{
    do ..Change("update SC_Data.ProductInventory set expirationDate = ? where productId = ? and quantity > 0", "2027-01-03", "PART014")
    set run = ##class(CrunchCo.Projection).Run("PART014", 14), all = run.canShip
    do $$$AssertTrue(all > 1960, "Every lot can ship today: "_all)
    set day = run.days.%Get(2)
    do $$$AssertEquals(day.date, "2026-12-13", "21 days before the expiry")
    do $$$AssertEquals(day.leaving, all - run.days.%Get(0).need - run.days.%Get(1).need, "what the need has not used leaves")
}

/// A lot on hold is not stock.
Method TestHeldLotIsNotStock()
{
    do ..Change("update SC_Data.ProductInventory set status = ? where productId = ?", "Hold", "PART001")
    do $$$AssertEquals(##class(CrunchCo.Projection).Run("PART001", 14).canShip, 0, "Candy Canes that can ship")
}

/// A carrier's new estimate moves the delivery; goods due today count from tomorrow.
Method TestDeliveryFollowsTheEstimate()
{
    set before = ##class(CrunchCo.Projection).Run("PART008", 14)
    do $$$AssertEquals(before.days.%Get(0).deliveries, 0, "Nothing is counted on the day it is still to be received")
    do ..Change("update SC_Data.SupplyShipment set updatedEta = ? where actualTimeOfArrival is null and uid in (select supplyShipmentId from SC_Data.SupplyShipmentLine where productId = ?)", "2027-03-01 00:00:00", "PART008")
    set after = ##class(CrunchCo.Projection).Run("PART008", 14)
    do $$$AssertTrue(after.short > before.short, "Later deliveries make it shorter: "_before.short_" to "_after.short)
    do $$$AssertEquals(after.inTransit, before.inTransit, "and stay in transit")
}

/// A cancelled order line is not supply.
Method TestCancelledLineIsNotSupply()
{
    do ..Change("update SC_Data.PurchaseOrderLine set status = ? where productId = ?", "CANCELLED", "PART014")
    do $$$AssertEquals(##class(CrunchCo.Projection).Run("PART014", 52).onOrder, 0, "On order")
}

}
