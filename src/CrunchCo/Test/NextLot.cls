/// The next lot to pick, on the loaded data, counted for 11 Dec 2026. Each change of data is rolled back.
Class CrunchCo.Test.NextLot Extends %UnitTest.TestCase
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

Method Lots(component As %String) As %SQL.StatementResult
{
    return ##class(%SQL.Statement).%ExecDirect(, "select uid, quantity from SC_Data.ProductInventory where productId = ? and quantity > 0 and expirationDate >= ? order by expirationDate, quantity", component, "2027-01-02")
}

Method TestOldestLotAStoreWillTake()
{
    set answer = ##class(CrunchCo.NextLot).For("PART008"), lots = ..Lots("PART008")
    do lots.%Next()
    do $$$AssertEquals(answer.lot.record, lots.%Get("uid"), "the oldest lot that can ship")
    do $$$AssertEquals(answer.usableFrom, "2027-01-02", "22 days after today")
    do $$$AssertEquals(answer.skipped.expired, 1, "expired lots passed over")
}

Method TestSmallerLotFirstOnEqualDates()
{
    set lots = ..Lots("PART007"), rows = 0
    while lots.%Next() && (rows < 2) { set rows = rows + 1, lot(rows) = lots.%Get("uid") }
    &sql(update SC_Data.ProductInventory set expirationDate = '2027-01-02 00:00:00', quantity = 500 where uid = :lot(1))
    &sql(update SC_Data.ProductInventory set expirationDate = '2027-01-02 00:00:00', quantity = 20 where uid = :lot(2))
    do $$$AssertEquals(##class(CrunchCo.NextLot).For("PART007").lot.record, lot(2), "the smaller of two lots with the same date")
}

Method TestHeldLotIsPassedOver()
{
    set first = ##class(CrunchCo.NextLot).For("PART008").lot.record
    &sql(update SC_Data.ProductInventory set status = 'Hold' where uid = :first)
    do $$$AssertNotEquals(##class(CrunchCo.NextLot).For("PART008").lot.record, first, "a lot on hold is not offered")
}

Method TestNothingToPick()
{
    &sql(update SC_Data.ProductInventory set quantity = 0 where productId = 'PART001')
    set answer = ##class(CrunchCo.NextLot).For("PART001")
    do $$$AssertNotTrue($isobject(answer.lot), "no lot")
    do $$$AssertTrue(answer.reason '= "", "and the reason: "_answer.reason)
}

Method TestUnknownComponent()
{
    do $$$AssertEquals(##class(CrunchCo.NextLot).For("NOPE"), "", "nothing for an unknown component")
}

/// The rule is the ShelfDays setting.
Method TestShelfDaysIsASetting()
{
    do $$$AssertStatusOK(##class(CrunchCo.Settings).Set("ShelfDays", 14))
    do $$$AssertEquals(##class(CrunchCo.NextLot).For("PART008").usableFrom, "2026-12-26", "15 days after today")
}

}
