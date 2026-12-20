Include %occStatus

/// The lot to pick next for a component: the one closest to its expiry that a store will still take.
Class CrunchCo.NextLot
{

/// Returns {component, name, asOf, usableFrom, skipped:{expired, shortDated}} with either lot:{record, quantity,
/// expiryDate, location} or reason; "" when there is no such component.
ClassMethod For(component As %String) As %DynamicObject
{
    &sql(select uid, name into :uid, :name from SC_Data.Product where uid = :component)
    if SQLCODE < 0 $$$ThrowSQLCODE(SQLCODE, %msg)
    if SQLCODE return ""
    set today = ##class(CrunchCo.Clock).Date(), usableFrom = ##class(CrunchCo.Clock).Date(##class(CrunchCo.Settings).Get("ShelfDays") + 1)
    set answer = {"component":(uid), "name":(name), "asOf":(today), "usableFrom":(usableFrom), "skipped":{"expired":0, "shortDated":0}}
    // one walk through the lots, oldest first; between equal dates the smaller, so that a lot is finished
    set lots = ##class(%SQL.Statement).%ExecDirect(, "select uid, quantity, expirationDate, siteLocationId, status from SC_Data.ProductInventory where productId = ? and quantity > 0 order by expirationDate, quantity, uid", uid)
    if lots.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$SQLCode, lots.%SQLCODE, lots.%Message))
    while lots.%Next() {
        set level = ##class(CrunchCo.Levels).Lot(lots.%Get("quantity"), lots.%Get("expirationDate"), lots.%Get("status"))
        if level = "Expired" set answer.skipped.expired = answer.skipped.expired + 1
        if level = "ShortDated" set answer.skipped.shortDated = answer.skipped.shortDated + 1
        if '$listfind($listbuild("LeavesThisWeek", "Good"), level) continue
        set answer.lot = {"record":(lots.%Get("uid")), "quantity":(+lots.%Get("quantity")), "expiryDate":($piece(lots.%Get("expirationDate"), " ")), "location":(lots.%Get("siteLocationId"))}
        quit
    }
    if '$isobject(answer.lot) set answer.reason = "No lot on hand can still be sent to a store"
    return answer
}

}
